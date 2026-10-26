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
##   * the wheel: Magie opens with the switch, its lists and a spell's refusal;
##     a release the authority refuses drops its cast there too.
## The resolver and what came with it: test_spell_resolver.gd.

const TREE_SPELLS := "../tools/blender_pixel/ui/energy_tree/spells"
const CORE_SPELLS: Array[String] = ["element_bolt"]
const ACTOR := "local"
const FRAME := 1.0/60.0
## How long the breath is held past its old 1.5 s limit (s).
const BREATH_LONG_S := 3.0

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
	var heading := Vector3.RIGHT
	func hand_point() -> Vector3:
		return Vector3.ZERO
	func aim(toward: Vector3) -> void:
		heading = Vector3(toward.x,0.0,toward.z).normalized()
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
	_check_charge()
	_check_free()
	_check_shield()
	_check_breath_and_wave()
	_check_kinds()
	_check_setting()
	_check_wheel()
	_check_hands()
	print("SPELL BOOK TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _check_data() -> void:
	SpellBook.reset()
	var ids := SpellBook.ids()
	check(SpellBook.rejected.is_empty(),"every spell of the data validates (rejected: %s)" % [SpellBook.rejected])
	# The ults have their own key and are no spell of the tree (test_spell_ults).
	var spells: Array[String] = []
	spells.assign(ids.filter(func(id: String) -> bool: return not SpellKinds.of(SpellBook.spec(id)) is UltimateSpell))
	check(spells.size()==6 and spells.has("element_bolt") and spells.has("discharge") and spells.has("rift_shield") and spells.has("ember_breath")
		and spells.has("earth_thrust") and spells.has("break_wave"),"the six spells of v1 are there (%s)" % [spells])
	var tree := DirAccess.open(ProjectSettings.globalize_path("res://").path_join(TREE_SPELLS))
	check(tree!=null,"the Rissgeflecht's spell source is readable")
	if tree==null: return
	var known: Array[String] = []
	for file: String in tree.get_files():
		if file.ends_with(".json"): known.append(file.get_basename())
	for id: String in spells:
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
	check(SpellSpec.from_data("test",_entry({"hit_stop_s":SpellSpec.MAX_HIT_STOP_S})).value("hit_stop_s")==SpellSpec.MAX_HIT_STOP_S,
		"a hit stop up to its bound builds (package 5)")
	var broken := {"an unknown kind":{"kind":"meteor"},"an unknown cast":{"cast":"dance"},"an unknown element":{"element":"void"},
		"a negative value":{"damage":-1.0},"damage beyond the bound":{"damage":SpellSpec.MAX_DAMAGE+1.0},
		"a reach beyond the bound":{"range_m":SpellSpec.MAX_REACH_M+1.0},"a speed beyond the bound":{"speed_mps":SpellSpec.MAX_SPEED_MPS+1.0},
		"a cooldown beyond the bound":{"cooldown_s":SpellSpec.MAX_SECONDS+1.0},"no cost at all":{"casts_per_pool":0},
		"an unknown move":{"move":{"release":"fly"}},"an unknown phase":{"move":{"dance":"root"}},
		"an unknown rider":{"riders":{"flame":[{"id":"cursed","duration":1.0,"magnitude":1.0}]}},
		"a rider of an unknown element":{"riders":{"void":[{"id":"burn","duration":1.0,"magnitude":1.0}]}},
		"a rider without a duration":{"riders":{"*":[{"id":"burn","duration":0.0,"magnitude":1.0}]}},
		"a slow factor above one":{"slow_scale":1.5},"an infinite value":{"damage":INF},
		"a hit stop beyond the bound":{"hit_stop_s":SpellSpec.MAX_HIT_STOP_S+0.1}}
	for what: String in broken:
		check(SpellSpec.from_data("test",_entry(broken[what]))==null,"%s fails closed" % what)
	check(SpellSpec.from_data("",_entry({}))==null and SpellSpec.from_data("test","bolt")==null,"no id or no entry fails closed")
	check(SpellSpec.from_data("test",_entry({"casts_per_pool":0,"hold_casts_per_pool_s":5}))==null,"a bolt that costs nothing at its start fails closed")
	check(SpellSpec.from_data("test",_entry({"range_m":null}))==null and SpellSpec.from_data("test",_entry({"speed_mps":"fast"}))==null,"a bolt without its flight values fails closed")
	# The broken text makes the engine report its parse error: announced for the suite's error check.
	print("EXPECTED ERROR: Parse JSON failed.")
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
	var discharge := SpellBook.spec("discharge")
	check(discharge.implemented() and discharge.move_in("hold")==SpellSpec.SLOW and discharge.start_cost(100.0)==0.0,"Rissentladung charges walking slowly and pays nothing at its start")
	check(is_equal_approx(discharge.charge_share(0.0),discharge.value("min_share")) and is_equal_approx(discharge.charge_share(0.5),0.5) and discharge.charge_share(5.0)==1.0,
		"an early release is a weaker share, a full charge the whole")
	check(SpellBook.ids().all(func(id: String) -> bool: return SpellBook.spec(id).implemented()),"all six spells of v1 can be cast")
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
	check(session.world!=null and session.world.spells.unlocked and session.world.spells.free,"the session hands it to the world it opens, its spells free")
	adapter.apply({SpellsDevSettingsAdapter.SETTING:false})
	check(not session.world.spells.unlocked and not session.world.spells.free,"and to the open world when it changes")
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
	var castable: Array[String] = []
	castable.assign(SpellBook.ids().filter(func(id: String) -> bool: return not SpellKinds.of(SpellBook.spec(id)) is UltimateSpell))
	check(tool.wheel.locked().is_empty() and tool.dial.spells()==castable and tool.dial.elements().size()==Entity.all_elements().size(),
		"with the switch it offers every spell (an ult has its own key) and every element")
	check(tool.dial.blocked(ModeWheel.SPELLS,"discharge").is_empty() and tool.dial.blocked(ModeWheel.SPELLS,"earth_thrust").is_empty(),"a built spell is not refused by the wheel")
	tool.wheel.choose(ModeWheel.SPELLS,"element_bolt")
	var art := BoltSpell.available(tool.magic.cast_element())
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
		check(AbilityIcons.has(ModeWheelDiscs.entry_disc(ModeWheel.SPELLS,id,"flame")),"%s has a disc (or its stand-in)" % id)
	for id: String in tool.dial.elements():
		check(not RiftToolWheel.entry_name(ModeWheel.ELEMENT,id).begins_with("ELEMENT_") and AbilityIcons.has(ModeWheelDiscs.entry_disc(ModeWheel.ELEMENT,id)),
			"the element %s has a name and a disc" % id)
	check(AbilityIcons.has(ModeWheelDiscs.layer_disc(ModeWheel.SPELLS,"flame")) and AbilityIcons.has(ModeWheelDiscs.layer_disc(ModeWheel.ELEMENT,"flame")),
		"both Magie layers have a disc")
	# A release the authority refuses ends the cast there too (the ults
	# session, 2026-10-18: a refused charge stayed busy for good).
	var spells: SpellAuthority = app.session.world.spells
	spells.unlocked = true
	var charge := spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT)
	app.session.world.positions[ACTOR] = Vector3(SpellAuthority.MAX_ORIGIN_OFFSET_M+5.0,0.0,0.0)
	if charge.ok: tool.magic._release("right",SpellKinds.of(SpellBook.spec("discharge")),charge.cast)
	app.session.world.positions[ACTOR] = Vector3.ZERO
	check(charge.ok and not spells.holding(ACTOR,int(charge.cast.id)) and spells.held(ACTOR)==0.0
		and spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT).get("reason","")!=SpellAuthority.REFUSED_BUSY,
		"a refused release drops its charge: the next cast is not refused as busy")
	spells.unlocked = false
	app.get_parent().remove_child(app)
	app.free()

## The cast clips' hand anchors (hands.json): read when whole, left out else.
func _check_hands() -> void:
	var path := "user://duskroot_test_runs/spell_hands.json"
	DirAccess.make_dir_recursive_absolute("user://duskroot_test_runs")
	var good := {"schema_version":1,"frame_size":[192,192],"pivot":[96,144],"pixel_size":0.01,"hands":["left","right"],
		"clips":{"cast_flick_right":{"east":[{"left":[100.5,110.5,-4.0,0],"right":[120.5,100.5,12.0,1]}]}}}
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(good))
	file.close()
	var read := PlayerCast.parse_hands(path)
	check(read.has("clips") and (read.clips.cast_flick_right.east as Array).size()==1,"whole hand anchors are read")
	good.schema_version = 2
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(good))
	file.close()
	check(PlayerCast.parse_hands(path).is_empty() and PlayerCast.parse_hands("user://no_such_hands.json").is_empty(),"another schema or no file leaves the anchors out")
	DirAccess.remove_absolute(path)

func _drain(spells: SpellAuthority, seconds: float) -> void:
	for tick in range(roundi(seconds/FRAME)): spells.tick(ACTOR,FRAME)

## A charged line (Rissentladung): held, paid at its release by its share.
func _check_charge() -> void:
	var world := DuskrootWorld.new()
	var spells := world.spells
	spells.unlocked = true
	var vitals := world.player_vitals(ACTOR)
	var spec := SpellBook.spec("discharge")
	var full := spec.full_cost(vitals.rift_energy_max)
	var before := vitals.rift_energy
	var begun := spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT)
	check(begun.ok and vitals.rift_energy==before and spells.cooldown_left(ACTOR,"discharge")==0.0,"a charge starts without cost or cooldown")
	var id := int(begun.cast.id)
	check(spells.holding(ACTOR,id) and spells.begin(ACTOR,"element_bolt","",Vector3.ZERO,Vector3.RIGHT).reason==SpellAuthority.REFUSED_BUSY,
		"while it is held no other spell starts")
	_drain(spells,0.5)
	check(is_equal_approx(spells.held(ACTOR),0.5),"its seconds count on the actor's tick")
	var early := spells.release(ACTOR,id,Vector3.ZERO,Vector3.RIGHT)
	check(early.ok and is_equal_approx(float(early.release.share),0.5) and is_equal_approx(before-vitals.rift_energy,full*0.5)
		and spells.cooldown_left(ACTOR,"discharge")>0.0,"released early it is a half shot for half the cost, and cools down")
	_drain(spells,spec.cooldown_s+FRAME)
	vitals.rift_energy = vitals.rift_energy_max
	var again := spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT)
	_drain(spells,spec.value("charge_s")*2.0)
	var whole := spells.release(ACTOR,int(again.cast.id),Vector3.ZERO,Vector3.RIGHT)
	check(whole.ok and float(whole.release.share)==1.0 and is_equal_approx(vitals.rift_energy_max-vitals.rift_energy,full),"a full charge is the whole shot at the full cost")
	_drain(spells,spec.cooldown_s+FRAME)
	var cut := spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT)
	var left := vitals.rift_energy
	spells.cancel(ACTOR,int(cut.cast.id))
	check(not spells.holding(ACTOR,int(cut.cast.id)) and vitals.rift_energy==left and spells.cooldown_left(ACTOR,"discharge")==0.0,"a charge cut short costs nothing and starts no cooldown")
	vitals.rift_energy = 0.0
	check(spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT).reason==SpellAuthority.REFUSED_ENERGY,"an empty pool charges nothing")

## Endless energy under the developer switch (user 2026-10-18): a start, a
## charge's release and a hold cost nothing, an empty pool casts; the
## cooldowns stay.
func _check_free() -> void:
	var world := DuskrootWorld.new()
	var spells := world.spells
	spells.unlocked = true
	spells.free = true
	var vitals := world.player_vitals(ACTOR)
	vitals.rift_energy = 0.0
	var bolt := spells.begin(ACTOR,"element_bolt","",Vector3.ZERO,Vector3.RIGHT)
	check(bolt.ok and vitals.rift_energy==0.0 and spells.cooldown_left(ACTOR,"element_bolt")>0.0,"free: a bolt from an empty pool, its cooldown kept")
	spells.release(ACTOR,int(bolt.cast.id),Vector3.ZERO,Vector3.RIGHT)
	var charge := spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT)
	_drain(spells,SpellBook.spec("discharge").value("charge_s"))
	var shot := spells.release(ACTOR,int(charge.cast.id),Vector3.ZERO,Vector3.RIGHT) if charge.ok else {"ok":false}
	check(charge.ok and shot.ok and vitals.rift_energy==0.0,"a full charge released for nothing")
	var shield := spells.begin(ACTOR,"rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	_drain(spells,1.0)
	check(shield.ok and spells.holding(ACTOR,int(shield.cast.id)) and vitals.rift_energy==0.0,"a shield held for nothing")

## The Rissschild: paid while held, it catches one hit and breaks; a parry
## inside its window.
func _check_shield() -> void:
	var world := DuskrootWorld.new()
	var spells := world.spells
	spells.unlocked = true
	var vitals := world.player_vitals(ACTOR)
	var spec := SpellBook.spec("rift_shield")
	check(spells.guard(ACTOR)==SpellAuthority.GUARD_NONE,"without a shield nothing is caught")
	var raised := spells.begin(ACTOR,"rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	check(raised.ok and spells.guard(ACTOR)==SpellAuthority.GUARD_PARRY,"a hit right after raising it is parried")
	check(not spells.holding(ACTOR,int(raised.cast.id)) and spells.cooldown_left(ACTOR,"rift_shield")>0.0,"and the shield breaks and cools down")
	check(spells.guard(ACTOR)==SpellAuthority.GUARD_NONE,"one hit only")
	_drain(spells,spec.cooldown_s+FRAME)
	var before := vitals.rift_energy
	var held := spells.begin(ACTOR,"rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	_drain(spells,1.0)
	check(is_equal_approx(before-vitals.rift_energy,spec.hold_cost_per_s(vitals.rift_energy_max)) ,"held it costs its share of the pool every second")
	check(spells.release(ACTOR,int(held.cast.id),Vector3.ZERO,Vector3.RIGHT).reason==SpellAuthority.REFUSED_INVALID,"a shield is lowered, never released")
	check(spells.guard(ACTOR)==SpellAuthority.GUARD_BLOCK,"after its window a hit is blocked")
	_drain(spells,spec.cooldown_s+FRAME)
	var lowered := spells.begin(ACTOR,"rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	check(spells.lower(ACTOR,int(lowered.cast.id)) and spells.guard(ACTOR)==SpellAuthority.GUARD_NONE,"lowered it catches nothing")
	_drain(spells,spec.cooldown_s+FRAME)
	var starved := spells.begin(ACTOR,"rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	vitals.rift_energy = 0.001
	_drain(spells,0.5)
	check(not spells.holding(ACTOR,int(starved.cast.id)),"a pool that runs dry breaks it")

## Glutatem: held, a pulse every tick_s, as long as the pool pays; Bruchwelle:
## its target within range, its dissolve paid once.
func _check_breath_and_wave() -> void:
	var world := DuskrootWorld.new()
	var spells := world.spells
	spells.unlocked = true
	var breath := SpellBook.spec("ember_breath")
	var begun := spells.begin(ACTOR,"ember_breath","",Vector3.ZERO,Vector3.RIGHT)
	var id := int(begun.cast.id)
	check(begun.ok and str(begun.cast.element)=="flame","Glutatem breathes flame whatever the caster's element")
	_drain(spells,breath.value("tick_s")*4.0+FRAME)
	check(spells.take_pulses(ACTOR,id)==4 and spells.take_pulses(ACTOR,id)==0,"a pulse every tick_s, each handed out once")
	# User 2026-10-18: it holds as long as the pool pays, no longest hold.
	var vitals := world.player_vitals(ACTOR)
	var before := vitals.rift_energy
	_drain(spells,BREATH_LONG_S)
	check(breath.value("max_hold_s")==0.0 and spells.holding(ACTOR,id) and vitals.rift_energy<before,"it holds on past its old limit, paid as it goes (%.1f s)" % BREATH_LONG_S)
	spells.tick(ACTOR,breath.value("tick_s")*0.5)
	var cone := SpellKinds.of(breath) as ConeSpell
	cone.drop_cast(spells,ACTOR,id)
	check(not spells.holding(ACTOR,id) and spells.cooldown_left(ACTOR,"ember_breath")>0.0,"lowered, it ends and cools down")
	check(cone.landing(spells,ACTOR,id,Spell.End.LET_GO)>0 and cone.landing(spells,ACTOR,id,Spell.End.LET_GO)==0,"the pulses due when it ended land once")
	_drain(spells,breath.cooldown_s+FRAME)
	vitals.rift_energy = vitals.rift_energy_max
	var starved := spells.begin(ACTOR,"ember_breath","",Vector3.ZERO,Vector3.RIGHT)
	var starved_id := int(starved.cast.id)
	_drain(spells,breath.value("tick_s")*2.0+FRAME)
	vitals.rift_energy = 0.0
	spells.tick(ACTOR,breath.value("tick_s"))
	check(not spells.holding(ACTOR,starved_id) and cone.landing(spells,ACTOR,starved_id,Spell.End.BROKEN)==2,"a tick the pool cannot pay ends it and brings no pulse")
	vitals.rift_energy = vitals.rift_energy_max
	_drain(spells,breath.cooldown_s+FRAME)
	var dropped := spells.begin(ACTOR,"ember_breath","",Vector3.ZERO,Vector3.RIGHT)
	var dropped_id := int(dropped.cast.id)
	check(spells.release(ACTOR,dropped_id,Vector3.ZERO,Vector3.RIGHT).reason==SpellAuthority.REFUSED_INVALID and spells.holding(ACTOR,dropped_id),
		"a breath is lowered, never released, and goes on")
	_drain(spells,breath.value("tick_s")*2.0+FRAME)
	cone.drop_cast(spells,ACTOR,dropped_id)
	check(cone.landing(spells,ACTOR,dropped_id,Spell.End.DROPPED)==0 and spells.take_pulses(ACTOR,dropped_id)==0,"a dropped breath lands no pulse, and its due ones are gone")
	var wave := SpellBook.spec("break_wave")
	var far := Vector3(30.0,0.0,0.0)
	var cast := spells.begin(ACTOR,"break_wave","",Vector3.ZERO,far)
	var left := spells.release(ACTOR,int(cast.cast.id),Vector3.ZERO,Vector3.RIGHT)
	var target: Vector3 = left.release.target
	check(left.ok and is_equal_approx(Vector2(target.x,target.z).length(),wave.value("target_range_m")),"a far aim lands at the wave's range (%.2f m)" % Vector2(target.x,target.z).length())
	var wave_id := int(cast.cast.id)
	check(not spells.take_dissolve(ACTOR,"tool_1"),"no stroke is paid by a wave before its ring is granted")
	check(not spells.grant_dissolve(ACTOR,wave_id+1,"spell_1") and spells.grant_dissolve(ACTOR,wave_id,"spell_1"),"the ring is granted to the released wave alone")
	check(not spells.grant_dissolve(ACTOR,wave_id,"spell_2"),"once")
	check(not spells.take_dissolve(ACTOR,"tool_9") and spells.take_dissolve(ACTOR,"spell_1") and not spells.take_dissolve(ACTOR,"spell_1"),
		"only that one intent is paid by the spell, once")
	var again := spells.begin(ACTOR,"break_wave","",Vector3.ZERO,far)
	check(again.reason==SpellAuthority.REFUSED_COOLDOWN,"the wave cools down")
	_drain(spells,wave.cooldown_s+FRAME)
	var next := spells.begin(ACTOR,"break_wave","",Vector3.ZERO,far)
	spells.release(ACTOR,int(next.cast.id),Vector3.ZERO,Vector3.RIGHT)
	spells.grant_dissolve(ACTOR,int(next.cast.id),"spell_3")
	spells.retire_dissolve(ACTOR)
	check(not spells.take_dissolve(ACTOR,"spell_3"),"a retired grant pays nothing (its intent was refused or done)")
	var flat := func(_column: Vector2i) -> int: return 8
	var ring := RingSpell.ring_targets(Vector3(10.0,0.0,10.0),wave.value("radius_m"),RingSpell.BAND_M,flat)
	var on_rim := ring.all(func(cell: Array) -> bool:
		var away := (Vector2(float(cell[0]),float(cell[1]))+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES-Vector2(10.0,10.0)
		return absf(away.length()-wave.value("radius_m"))<=RingSpell.BAND_M*0.5 and int(cell[2])==7)
	check(ring.size()>30 and on_rim,"the furrow is the rim of its circle, one step down (%d columns)" % ring.size())

## The class structure (user 2026-10-17): every kind of the data has its class
## below Spell, on the right base, and the base decides start cost, cooldown
## and whether a cast is held or released.
func _check_kinds() -> void:
	var bases := {"bolt":InstantSpell,"slam_area":InstantSpell,"ring":InstantSpell,"line":ChargedSpell,"shield":HeldSpell,"cone":HeldSpell,"beast":UltimateSpell}
	for kind_id: String in SpellSpec.KINDS:
		check(SpellKinds.has(kind_id),"the kind %s has a behaviour" % kind_id)
	for id: String in SpellBook.ids():
		var spec := SpellBook.spec(id)
		var kind := SpellKinds.of(spec)
		check(kind!=null and kind.spec==spec and is_instance_of(kind,bases[spec.kind]) and is_instance_of(kind,Spell),"%s behaves as its kind on its base" % id)
		check(kind==SpellKinds.of(spec),"%s's behaviour is built once and shared" % id)
		check(kind.held()==(spec.cast=="charge"),"%s is held exactly when it is charged" % id)
		if is_instance_of(kind,InstantSpell):
			check(kind.cools_at_start() and kind.start_cost(100.0)>0.0 and kind.releasable(),"%s pays and cools at its start" % id)
		else:
			check(not kind.cools_at_start() and kind.start_cost(100.0)==0.0,"%s pays nothing at its start and cools at its end" % id)
		check(kind.releasable()==not is_instance_of(kind,HeldSpell),"%s is released unless it is held" % id)
		# A hit is answered by the kind's guard (the shield's in _check_shield,
		# the ult's in test_spell_ults); only an ult's forming is untouchable.
		check(kind.untouchable({})==is_instance_of(kind,UltimateSpell),"only an ult's forming is untouchable (%s)" % id)
	check(SpellKinds.of(null)==null and not SpellKinds.has("meteor"),"no spec or an unknown kind has no behaviour")
