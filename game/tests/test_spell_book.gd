extends SceneTree
## Spells v1: data, authority and the wheel (Documentation/plan/spells.md §2,
## §7, §7.1), headless:
##   * every entry of game/data/spells/combat.json validates, and the spells
##     are the Rissgeflecht's own (the bolt is the one core spell beside them);
##   * a broken entry fails closed: out of bounds, an unknown kind, rider or
##     element, a spell that costs nothing;
##   * what a cast carries: its element, riders, push and costs;
##   * the authority: locked without the developer switch, a spell still to
##     be built, the element rule, the cost taken once, the cooldown, a cast
##     from afar, an event of plain values;
##   * the developer setting reaches the session and every world it opens;
##   * the wheel: Magie opens with the switch, its lists and a spell's refusal.

const TREE_SPELLS := "../tools/blender_pixel/ui/energy_tree/spells"
const CORE_SPELLS: Array[String] = ["element_bolt"]
const ACTOR := "local"
const FRAME := 1.0/60.0

## The rift tool on the player's own plot, without a scene world.
class PlotTool extends RiftTool:
	func on_own_plot() -> bool:
		return true

class FakeSession extends RefCounted:
	var world := DuskrootWorld.new()
	var actor_id := DuskrootSession.SOLO_ACTOR

class FakeApp extends Node:
	var session := FakeSession.new()
	var player: Node3D = null
	var audio: Node = null

## The body's answer to a cast, chosen by the test.
class FakeCast extends RefCounted:
	var answer := ""
	var begun := 0
	func ready_for(_spec: SpellSpec, _toward: Vector3) -> String:
		return answer
	func begin(_spec: SpellSpec, _toward: Vector3, _release: Callable) -> bool:
		begun += 1
		return answer.is_empty()

class FakeBody extends Node3D:
	var cast := FakeCast.new()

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
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	_check_data()
	_check_bounds()
	_check_values()
	_check_authority()
	_check_setting()
	_check_wheel()
	print("SPELL BOOK TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _check_data() -> void:
	SpellBook.reset()
	var ids := SpellBook.ids()
	check(SpellBook.rejected.is_empty(),"every spell of the data validates (rejected: %s)" % [SpellBook.rejected])
	check(ids.size()==6 and ids.has("element_bolt") and ids.has("discharge") and ids.has("rift_shield") and ids.has("ember_breath")
		and ids.has("earth_thrust") and ids.has("break_wave"),"the six spells of v1 are there (%s)" % [ids])
	var tree := DirAccess.open(ProjectSettings.globalize_path("res://").path_join(TREE_SPELLS))
	check(tree!=null,"the Rissgeflecht's spell source is readable")
	if tree==null: return
	var known: Array[String] = []
	for file: String in tree.get_files():
		if file.ends_with(".json"): known.append(file.get_basename())
	for id: String in ids:
		check(known.has(id) or CORE_SPELLS.has(id),"%s is a spell of the Rissgeflecht or a core spell" % id)
	for id: String in ids:
		check(not DuskrootLocale.t("SPELL_"+id.to_upper()).begins_with("SPELL_"),"%s has a name" % id)

func _entry(changes: Dictionary) -> Dictionary:
	var entry := {"kind":"bolt","form":"burst","element":"own","cast":"flick","move":{"release":"root"},"casts_per_pool":40,
		"cooldown_s":0.3,"damage":14.0,"speed_mps":14.0,"range_m":9.0,"hit_reach_m":0.3,"hit_height_m":1.5}
	entry.merge(changes,true)
	return entry

func _check_bounds() -> void:
	check(SpellSpec.from_data("test",_entry({}))!=null,"a complete entry builds")
	var broken := {"an unknown kind":{"kind":"meteor"},"an unknown cast":{"cast":"dance"},"an unknown element":{"element":"void"},
		"a negative value":{"damage":-1.0},"damage beyond the bound":{"damage":SpellSpec.MAX_DAMAGE+1.0},
		"a reach beyond the bound":{"range_m":SpellSpec.MAX_REACH_M+1.0},"a speed beyond the bound":{"speed_mps":SpellSpec.MAX_SPEED_MPS+1.0},
		"a cooldown beyond the bound":{"cooldown_s":SpellSpec.MAX_SECONDS+1.0},"no cost at all":{"casts_per_pool":0},
		"an unknown move":{"move":{"release":"fly"}},"an unknown phase":{"move":{"dance":"root"}},
		"an unknown rider":{"riders":{"flame":[{"id":"cursed","duration":1.0,"magnitude":1.0}]}},
		"a rider of an unknown element":{"riders":{"void":[{"id":"burn","duration":1.0,"magnitude":1.0}]}},
		"a rider without a duration":{"riders":{"*":[{"id":"burn","duration":0.0,"magnitude":1.0}]}},
		"a slow factor above one":{"slow_scale":1.5},"an infinite value":{"damage":INF}}
	for what: String in broken:
		check(SpellSpec.from_data("test",_entry(broken[what]))==null,"%s fails closed" % what)
	check(SpellSpec.from_data("",_entry({}))==null and SpellSpec.from_data("test","bolt")==null,"no id or no entry fails closed")
	check(SpellSpec.from_data("test",_entry({"casts_per_pool":0,"hold_casts_per_pool_s":5}))==null,"a bolt that costs nothing at its start fails closed")
	check(SpellSpec.from_data("test",_entry({"range_m":null}))==null and SpellSpec.from_data("test",_entry({"speed_mps":"fast"}))==null,"a bolt without its flight values fails closed")
	check(SpellBook.parse("{\"version\":2,\"spells\":{}}").is_empty() and SpellBook.parse("not json").is_empty(),"another version or broken text loads nothing")
	var mixed := SpellBook.parse(JSON.stringify({"version":SpellBook.VERSION,"spells":{"good":_entry({}),"bad":_entry({"kind":"meteor"})}}))
	check(mixed.has("good") and not mixed.has("bad") and SpellBook.rejected==(["bad"] as Array[String]),"a broken entry is left out and named, the rest loads")
	SpellBook.reset()

func _check_values() -> void:
	var bolt := SpellBook.spec("element_bolt")
	check(bolt!=null and bolt.implemented() and bolt.cast=="flick" and bolt.move_in("release")==SpellSpec.ROOT,"the bolt is a rooted flick the game can cast")
	if bolt==null: return
	check(bolt.element_for("frost")=="frost" and SpellBook.spec("ember_breath").element_for("frost")=="flame","a spell of the own element takes the caster's, a bound one keeps its own")
	var riders := bolt.riders_for("flame")
	check(riders.size()==1 and riders[0].id=="burn","a flame bolt burns")
	riders[0].duration = 99.0
	check(float(bolt.riders_for("flame")[0].duration)<99.0,"riders are handed out as copies")
	check(bolt.riders_for("sun").is_empty(),"sun, moon and star carry no rider until A6")
	check(bolt.push_for("earth")>bolt.push_for("flame"),"an earth bolt pushes harder")
	check(is_equal_approx(bolt.start_cost(100.0),100.0/40.0) and bolt.hold_cost_per_s(100.0)==0.0,"the bolt costs a 40th of the pool and nothing held")
	check(not SpellBook.spec("discharge").implemented() and SpellBook.spec("discharge").move_in("hold")==SpellSpec.SLOW,"Rissentladung charges walking slowly and comes later")
	check(SpellBook.spec("break_wave").riders_for("water")[0].id=="stagger","a rider for every element applies whatever the element")

func _check_authority() -> void:
	var world := DuskrootWorld.new()
	var spells := world.spells
	var at := Vector3(1.0,0.0,2.0)
	var target := at+Vector3(4.0,0.0,0.0)
	var refused := spells.begin(ACTOR,"element_bolt","",at,target)
	check(not refused.ok and refused.reason==SpellAuthority.REFUSED_LOCKED,"without the developer switch every spell is locked")
	spells.unlocked = true
	check(spells.begin(ACTOR,"meteor","",at,target).reason==SpellAuthority.REFUSED_UNKNOWN,"an unknown spell is refused")
	check(spells.begin(ACTOR,"discharge","",at,target).reason==SpellAuthority.REFUSED_COMING,"a spell still to be built is refused")
	check(spells.begin("stranger","element_bolt","",at,target).reason==SpellAuthority.REFUSED_DEAD,"an actor without vitals casts nothing")
	check(spells.begin(ACTOR,"element_bolt","",Vector3(NAN,0,0),target).reason==SpellAuthority.REFUSED_INVALID,"a broken origin is refused")
	world.set_position(ACTOR,at)
	check(spells.begin(ACTOR,"element_bolt","",at+Vector3(SpellAuthority.MAX_ORIGIN_OFFSET_M+1.0,0,0),target).reason==SpellAuthority.REFUSED_INVALID,
		"a cast from afar of where the actor stands is refused")
	check(spells.begin(ACTOR,"element_bolt","void",at,target).reason==SpellAuthority.REFUSED_ELEMENT,"an element that does not exist is refused")
	var vitals := world.player_vitals(ACTOR)
	var before := vitals.rift_energy
	var own := world.player_entity(ACTOR).primary_element
	var done := spells.begin(ACTOR,"element_bolt","",at,target)
	check(done.ok and is_equal_approx(before-vitals.rift_energy,before/40.0),"a cast takes its cost once")
	var cast: Dictionary = done.get("cast",{})
	check(str(cast.get("element",""))==own and str(cast.get("spell",""))=="element_bolt" and str(cast.get("actor",""))==ACTOR and cast.origin==at and cast.target==target,
		"the cast event names the actor, the spell, the own element and the points")
	check(_plain(cast),"the cast event holds plain values only")
	check(spells.begin(ACTOR,"element_bolt","",at,target).reason==SpellAuthority.REFUSED_COOLDOWN,"the bolt waits for its cooldown")
	check(not spells.release(ACTOR,int(cast.id)+7,at,Vector3.RIGHT).ok,"a release of a cast never begun is refused")
	check(not spells.release(ACTOR,int(cast.id),at+Vector3(SpellAuthority.MAX_ORIGIN_OFFSET_M+1.0,0,0),Vector3.RIGHT).ok,"a release far from where the actor stands is refused")
	var left := spells.release(ACTOR,int(cast.id),at+Vector3(0.3,0.55,0.0),Vector3(2.0,1.0,0.0))
	check(left.ok and left.release.heading==Vector3.RIGHT and str(left.release.element)==own and _plain(left.release),"the cast leaves once, level, with its element")
	check(not spells.release(ACTOR,int(cast.id),at,Vector3.RIGHT).ok,"and never twice")
	for tick in range(ceili(SpellBook.spec("element_bolt").cooldown_s/FRAME)+1): spells.tick(ACTOR,FRAME)
	check(spells.cooldown_left(ACTOR,"element_bolt")==0.0,"the cooldown runs off by the ticks")
	var other := "frost" if own!="frost" else "flame"
	var chosen := spells.begin(ACTOR,"element_bolt",other,at,target)
	check(chosen.ok and str(chosen.cast.element)==other and int(chosen.cast.id)>int(cast.id),"with the switch the bolt takes another element, ids rise")
	spells.unlocked = false
	check(spells.allowed_element(world,ACTOR,SpellBook.spec("element_bolt"),other).is_empty() and spells.allowed_element(world,ACTOR,SpellBook.spec("element_bolt"),"")==own,
		"without the switch only the own element is allowed")
	spells.unlocked = true
	for tick in range(ceili(1.0/FRAME)): spells.tick(ACTOR,FRAME)
	vitals.rift_energy = 0.0
	var empty_before := vitals.rift_energy
	check(spells.begin(ACTOR,"element_bolt","",at,target).reason==SpellAuthority.REFUSED_ENERGY and vitals.rift_energy==empty_before
		and spells.cooldown_left(ACTOR,"element_bolt")==0.0,"an empty pool refuses and starts no cooldown")
	world.reset_runtime()
	check(spells.cooldown_left(ACTOR,"element_bolt")==0.0,"a reset forgets the cooldowns")

func _plain(value: Variant) -> bool:
	if value is Dictionary:
		for key: Variant in value:
			if not key is String or not _plain(value[key]): return false
		return true
	return value is String or value is int or value is float or value is bool or value is Vector3

func _check_setting() -> void:
	var definition := SettingsSchema.definitions().filter(func(entry: Dictionary) -> bool: return entry.id==SpellsDevSettingsAdapter.SETTING)
	check(definition.size()==1 and definition[0].default==false and definition[0].category=="general","the developer switch is a general setting, off by default")
	var session := DuskrootSession.new()
	var adapter := SpellsDevSettingsAdapter.new()
	adapter.bind(session)
	check(adapter.apply({SpellsDevSettingsAdapter.SETTING:true})==OK and session.spells_unlocked,"the setting reaches the session")
	check(adapter.apply({SpellsDevSettingsAdapter.SETTING:"yes"})==ERR_INVALID_DATA and session.spells_unlocked,"a broken value is refused and changes nothing")
	session.open(null,null)
	check(session.world!=null and session.world.spells.unlocked,"the session hands it to the world it opens")
	adapter.apply({SpellsDevSettingsAdapter.SETTING:false})
	check(not session.world.spells.unlocked,"and to the open world when it changes")
	session.close()
	session.free()

func _check_wheel() -> void:
	var wheel := ModeWheel.new()
	wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	check(wheel.locked()=="A6" and wheel.layers()==[ModeWheel.SPELLS,ModeWheel.ELEMENT],"Magie holds Zauber and Element and is locked until A6")
	wheel.unlocked = [ModeWheel.MAGIC] as Array[String]
	check(wheel.locked().is_empty() and wheel.locked_phase(ModeWheel.BIND)=="A7" and wheel.action()==ModeWheel.MAGIC,"the switch opens Magie only")
	var app := FakeApp.new()
	root.add_child(app)
	var tool := PlotTool.new()
	tool.app = app
	tool.dial.tool = tool
	tool.fight.tool = tool
	tool.magic.tool = tool
	app.add_child(tool)
	tool.set_process(false)
	tool.set_process_input(false)
	tool.dial.sync()
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	check(tool.wheel.locked()=="A6" and tool.dial.spells().is_empty(),"without the switch the wheel offers no spell")
	app.session.world.spells.unlocked = true
	tool.dial.sync()
	check(tool.wheel.locked().is_empty() and tool.dial.spells()==SpellBook.ids() and tool.dial.elements().size()==Entity.all_elements().size(),
		"with the switch it offers every spell and every element")
	check(tool.dial.blocked(ModeWheel.SPELLS,"discharge")==DuskrootLocale.t("SPELL_COMING"),"a spell still to be built is named so")
	tool.wheel.choose(ModeWheel.SPELLS,"element_bolt")
	var art := ElementBolt.available(tool.magic.cast_element())
	check(tool.dial.refusal()==("" if art else DuskrootLocale.t("SPELL_NO_ART")),"the use button names a bolt without its look")
	# A refused cast takes nothing: no look, a body that cannot, a locked mode.
	var body := FakeBody.new()
	app.add_child(body)
	app.player = body
	tool.target_point = Vector3(3.0,0.0,0.0)
	var vitals: PlayerVitalsState = app.session.world.player_vitals(ACTOR)
	var energy := vitals.rift_energy
	tool.magic.press()
	check(vitals.rift_energy==energy and body.cast.begun==0 and (art or tool.message==DuskrootLocale.t("SPELL_NO_ART")),"a bolt without its look is refused and costs nothing")
	body.cast.answer = PlayerCast.NO_CLIP
	tool.magic.press()
	check(vitals.rift_energy==energy and body.cast.begun==0,"a body without its cast clips refuses before anything is paid")
	app.session.world.spells.unlocked = false
	body.cast.answer = ""
	tool.magic.press()
	check(vitals.rift_energy==energy and body.cast.begun==0,"a locked Magie casts nothing")
	for id: String in tool.dial.spells():
		check(not RiftToolWheel.entry_name(ModeWheel.SPELLS,id).is_empty(),"%s has a wheel name" % id)
		check(AbilityIcons.has(ModeWheelHud.entry_disc(ModeWheel.SPELLS,id,"flame")),"%s has a disc (or its stand-in)" % id)
	for id: String in tool.dial.elements():
		check(not RiftToolWheel.entry_name(ModeWheel.ELEMENT,id).begins_with("ELEMENT_") and AbilityIcons.has(ModeWheelHud.entry_disc(ModeWheel.ELEMENT,id)),
			"the element %s has a name and a disc" % id)
	check(AbilityIcons.has(ModeWheelHud.layer_disc(ModeWheel.SPELLS,"flame")) and AbilityIcons.has(ModeWheelHud.layer_disc(ModeWheel.ELEMENT,"flame")),
		"both Magie layers have a disc")
	app.get_parent().remove_child(app)
	app.free()
