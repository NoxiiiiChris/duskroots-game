extends SceneTree
## Spells improvement plan, package 1 (user 2026-10-21: the resolver now, its
## bonuses from A6; combat.json the one source; names per element; clear
## refusal reasons), headless:
##   * the resolver: a spell's own data unchanged without anything to apply,
##     numbers add then multiply then SET, a source once per number, riders by
##     id, bounds kept (fails closed), a snapshot any peer rebuilds;
##   * focus-form shapes: only the Klinge's filled, a form's part merged over
##     the rest, a broken shape refused when the data loads;
##   * a cast keeps its snapshot to its end, no caster's values reach another's
##     cast or the shared behaviour, modifiers that break a bound refuse it;
##   * spell numbers in texts (SpellText); names per element; each refusal
##     names its own reason and sounds it.

const ACTOR := "local"
const FRAME := 1.0/60.0

## A caster whose libraries are all loaded (the bolt's refusal reasons).
class LoadedMagic extends RiftToolMagic:
	func library_ready(_role: String, _root: String) -> bool:
		return true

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
	_check_resolver()
	_check_shapes()
	_check_cast_snapshot()
	_check_text_numbers()
	_check_names_and_reasons()
	print("SPELL RESOLVER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _entry(changes: Dictionary) -> Dictionary:
	var entry := {"kind":"bolt","form":"burst","element":"own","cast":"flick","move":{"release":"root"},"casts_per_pool":40,
		"cooldown_s":0.3,"damage":14.0,"speed_mps":14.0,"range_m":9.0,"hit_reach_m":0.3,"hit_height_m":1.5}
	entry.merge(changes,true)
	return entry

func _drain(spells: SpellAuthority, seconds: float) -> void:
	for tick in range(roundi(seconds/FRAME)): spells.tick(ACTOR,FRAME)

## The resolver: a spell's own data back without anything to apply, numbers
## add then multiply then SET, a source once per number, riders by id,
## bounds kept (fails closed), a snapshot any peer rebuilds.
func _check_resolver() -> void:
	SpellBook.reset()
	var bolt := SpellBook.spec("element_bolt")
	var discharge := SpellBook.spec("discharge")
	check(SpellResolver.resolve(bolt)==bolt and SpellResolver.resolve(discharge,SpellResolver.DEFAULT_SHAPE)==discharge
		and SpellResolver.resolve(discharge,"force")==discharge,"nothing to apply gives the spell's own data (the Klinge's empty shape, a form without one)")
	var damage := discharge.value("damage")
	var mods := [{"source":"level","op":SpellResolver.ADD,"key":"damage","value":6.0},{"source":"imprint","op":SpellResolver.MUL,"key":"damage","value":0.5},
		{"source":"level","op":SpellResolver.ADD,"key":"damage","value":4.0},{"source":"socket","op":SpellResolver.MUL,"key":"length_m","value":-0.25}]
	var resolved := SpellResolver.resolve(discharge,"",mods)
	check(resolved!=null and resolved!=discharge and is_equal_approx(resolved.value("damage"),(damage+4.0)*1.5)
		and is_equal_approx(resolved.value("length_m"),discharge.value("length_m")*0.75),"numbers add, then multiply; a source counts once per number (its last)")
	if resolved==null: return
	check(resolved.sources==(["level","imprint","socket"] as Array[String]) and resolved.shape==SpellResolver.DEFAULT_SHAPE and resolved.shapes.is_empty(),
		"a resolved spec names its sources and its shape and is not shaped again")
	check(discharge.value("damage")==damage and not discharge.entry.has("sources") and discharge.shape.is_empty(),"the spell's own data stays as it was")
	var fixed := SpellResolver.resolve(discharge,"",[{"source":"a","op":SpellResolver.ADD,"key":"cooldown_s","value":1.0},
		{"source":"b","op":SpellResolver.SET,"key":"cooldown_s","value":0.5}])
	check(fixed!=null and is_equal_approx(fixed.cooldown_s,0.5),"a SET has the last word")
	var broken := {"a bound broken":[{"source":"a","op":SpellResolver.MUL,"key":"damage","value":100.0}],
		"a structure key":[{"source":"a","op":SpellResolver.SET,"key":"kind","value":1.0}],
		"an unknown op":[{"source":"a","op":"pow","key":"damage","value":2.0}],
		"no source":[{"op":SpellResolver.ADD,"key":"damage","value":1.0}],
		"a value that is no number":[{"source":"a","op":SpellResolver.ADD,"key":"damage","value":"much"}],
		"a negative result":[{"source":"a","op":SpellResolver.SET,"key":"damage","value":-1.0}],
		"an unknown rider":[{"source":"a","op":SpellResolver.RIDER,"element":"flame","rider":{"id":"cursed","duration":1.0,"magnitude":1.0}}],
		"no modifier at all":["damage"]}
	for what: String in broken:
		check(SpellResolver.resolve(discharge,"",broken[what])==null,"%s fails closed" % what)
	var burning := SpellResolver.resolve(bolt,"",[{"source":"socket","op":SpellResolver.RIDER,"element":"flame","rider":{"id":"burn","duration":6.0,"magnitude":4.0}},
		{"source":"imprint","op":SpellResolver.RIDER,"element":"frost","rider":{"id":"wet","duration":5.0,"magnitude":1.0}}])
	check(burning!=null and burning.riders_for("flame").size()==1 and is_equal_approx(float(burning.riders_for("flame")[0].duration),6.0)
		and burning.riders_for("frost").size()==2 and float(bolt.riders_for("flame")[0].duration)<6.0,"a rider replaces the one of its id and joins the others")
	var snapshot := SpellResolver.snapshot(resolved)
	var rebuilt := SpellResolver.from_snapshot("discharge",JSON.parse_string(JSON.stringify(snapshot)))
	check(rebuilt!=null and is_equal_approx(rebuilt.value("damage"),resolved.value("damage")) and rebuilt.sources==resolved.sources,
		"a snapshot crosses as plain values and rebuilds the same spec")
	check(SpellResolver.from_snapshot("discharge",{"rev":SpellResolver.REVISION+1,"entry":snapshot.entry})==null and SpellResolver.from_snapshot("discharge","x")==null,
		"another format or no snapshot rebuilds nothing")
	SpellBook.reset()

## Focus-form shapes (user 2026-10-21: prepared now, only the Klinge filled):
## a form's part merged over the rest, checked when the data loads.
func _check_shapes() -> void:
	for id: String in ["discharge","rift_shield","break_wave"]:
		var own := SpellBook.spec(id)
		check(own.shapes.keys()==[SpellResolver.DEFAULT_SHAPE] and own.shape.is_empty(),"%s takes the focus form's shape, only the Klinge's for now" % id)
	var spec := SpellSpec.from_data("test",_entry({"shapes":{"blade":{},"force":{"damage":30.0,"range_m":4.0}}}))
	check(spec!=null and spec.shapes.size()==2,"a spell with a shape per focus form builds")
	if spec==null: return
	var force := SpellResolver.resolve(spec,"force")
	check(force!=null and force.shape=="force" and force.value("damage")==30.0 and force.value("range_m")==4.0 and force.value("speed_mps")==spec.value("speed_mps"),
		"a focus form's shape changes only what it names")
	var broken := {"a shape for today's strike":{"shapes":{"strike":{}}},"a shape that breaks a bound":{"shapes":{"force":{"damage":SpellSpec.MAX_DAMAGE+1.0}}},
		"a shape inside a shape":{"shapes":{"force":{"shapes":{}}}},"a shape that is no part":{"shapes":{"force":3}},"an unknown own shape":{"shape":"dance"}}
	for what: String in broken:
		check(SpellSpec.from_data("test",_entry(broken[what]))==null,"%s fails closed" % what)

## A cast keeps what was resolved for its caster to its end, and no caster's
## values reach another's cast or the shared behaviour.
func _check_cast_snapshot() -> void:
	SpellBook.reset()
	var world := DuskrootWorld.new()
	var spells := world.spells
	spells.unlocked = true
	var other := "second"
	check(world.add_player(other),"a second player joins")
	var base := SpellBook.spec("discharge")
	var bonus := [{"source":"level","op":SpellResolver.MUL,"key":"damage","value":0.5},{"source":"level","op":SpellResolver.SET,"key":"cooldown_s","value":2.0}]
	spells.loadout = func(actor: String, _spell_id: String) -> Dictionary: return {"mods":bonus} if actor==ACTOR else {}
	check(spells.spec_for(other,"discharge")==base and is_equal_approx(spells.spec_for(ACTOR,"discharge").value("damage"),base.value("damage")*1.5),
		"each caster's spec: its own modifiers, the spell's data for one without")
	var mine := spells.begin(ACTOR,"discharge","",Vector3.ZERO,Vector3.RIGHT)
	var theirs := spells.begin(other,"discharge","",Vector3.ZERO,Vector3.RIGHT)
	check(mine.ok and theirs.ok and mine.cast.has("snapshot") and not theirs.cast.has("snapshot"),"only a cast that differs from its spell's data carries a snapshot")
	if not mine.ok or not theirs.ok: return
	check(JSON.parse_string(JSON.stringify(mine.cast.snapshot)) is Dictionary,"the snapshot is plain values")
	check(is_equal_approx(spells.kind_of(mine.cast).spec.value("damage"),base.value("damage")*1.5) and spells.kind_of(theirs.cast).spec==base
		and SpellKinds.of(base).spec==base,"each cast acts with its own spec, the shared behaviour keeps the spell's data")
	var peer := DuskrootWorld.new().spells
	check(is_equal_approx(peer.spec_of(mine.cast).value("damage"),base.value("damage")*1.5),"a peer rebuilds the cast's spec from its snapshot alone")
	# The caster's modifiers change mid-charge: the cast keeps its own.
	spells.loadout = Callable()
	_drain(spells,base.value("charge_s"))
	var left := spells.release(ACTOR,int(mine.cast.id),Vector3.ZERO,Vector3.RIGHT)
	check(left.ok and is_equal_approx(spells.cooldown_left(ACTOR,"discharge"),2.0),"its release and cooldown follow the cast's snapshot")
	spells.loadout = func(_actor: String, _spell_id: String) -> Dictionary:
		return {"mods":[{"source":"broken","op":SpellResolver.MUL,"key":"damage","value":100.0}]}
	check(spells.begin(other,"element_bolt","",Vector3.ZERO,Vector3.RIGHT).reason==SpellAuthority.REFUSED_INVALID,"modifiers that break a bound refuse the cast")
	SpellBook.reset()

## Spell numbers in texts (SpellText): the language's decimals, the word for
## one or many, nothing filled for a number the spell lacks.
func _check_text_numbers() -> void:
	var discharge := SpellBook.spec("discharge")
	check(SpellText.number(0.8,"de")=="0,8" and SpellText.number(2.5,"en")=="2.5" and SpellText.number(10.0,"de")=="10" and SpellText.number(1.25,"de")=="1,25",
		"numbers in the language's decimals, whole ones without")
	check(SpellText.fill("{charge_s|Sekunde|Sekunden} halten, {length_m} m",discharge,"de")=="1 Sekunde halten, 8 m","a number and its word for one")
	var slow := SpellResolver.resolve(discharge,"",[{"source":"a","op":SpellResolver.SET,"key":"charge_s","value":1.5}])
	check(SpellText.fill("hold {charge_s|second|seconds}",slow,"en")=="hold 1.5 seconds","the word for many")
	check(SpellText.fill("{no_such_value} m",discharge,"de")==null and SpellText.fill("{length_m}",null,"de")==null,"a number the spell lacks fills nothing")

## Names per element (user 2026-10-21) and the reasons a cast is refused.
func _check_names_and_reasons() -> void:
	var names := {}
	for element: String in Entity.all_elements():
		var name := RiftToolWheel.entry_name(ModeWheel.SPELLS,"element_bolt",element)
		check(not name.begins_with("SPELL_") and name!=DuskrootLocale.t("SPELL_ELEMENT_BOLT"),"the element bolt has a name of its own for %s" % element)
		names[name] = true
	check(names.size()==Entity.all_elements().size(),"every element's name differs")
	check(RiftToolWheel.entry_name(ModeWheel.SPELLS,"discharge","flame")==DuskrootLocale.t("SPELL_DISCHARGE")
		and RiftToolWheel.entry_name(ModeWheel.SPELLS,"element_bolt")==DuskrootLocale.t("SPELL_ELEMENT_BOLT"),"a spell without element names, or no element, keeps its own")
	var magic := LoadedMagic.new()
	var bolt := SpellKinds.of(SpellBook.spec("element_bolt"))
	check(bolt.unready(magic,"flame")==Spell.UNREADY_LOADING,"a bolt without its pool still loads")
	var flying := MobProjectile.made(BoltSpell.bolt_spec())
	flying.visible = true
	magic.bolts = [flying] as Array[MobProjectile]
	check(bolt.unready(magic,"flame")==Spell.UNREADY_IN_FLIGHT and not bolt.ready(magic,"flame"),"every bolt of the pool in flight")
	flying.visible = false
	check(bolt.unready(magic,"flame").is_empty() and bolt.ready(magic,"flame"),"a free bolt is ready")
	flying.free()
	check(magic._reason(Spell.UNREADY_LOADING)==DuskrootLocale.t("SPELL_LOADING") and magic._reason(Spell.UNREADY_IN_FLIGHT)==DuskrootLocale.t("SPELL_ALL_FLYING")
		and magic._reason(PlayerCast.NOT_NOW)==DuskrootLocale.t("SPELL_BUSY") and magic._reason(SpellAuthority.REFUSED_COOLDOWN)==DuskrootLocale.t("SPELL_COOLDOWN"),
		"each refusal names its own reason")
	check(DuskrootLocale.t("SPELL_LOADING")!=DuskrootLocale.t("SPELL_COOLDOWN") and DuskrootLocale.t("SPELL_BUSY")!=DuskrootLocale.t("SPELL_COOLDOWN"),
		"loading and busy are no cooldown")
	# Each reason sounds its own (user 2026-10-21: rift energy that does not catch).
	var catalogue := SfxCatalogue.new()
	var sounds: Array = RiftToolMagic.REASON_SOUNDS.values()
	check(sounds.size()==5 and sounds.all(func(id: StringName) -> bool: return catalogue.has(id) and catalogue.stream(id)!=null),
		"every refusal's sound is in the catalogue and plays")
	check(RiftToolMagic.REASON_SOUNDS.has(Spell.UNREADY_LOADING) and RiftToolMagic.REASON_SOUNDS.has(Spell.UNREADY_IN_FLIGHT)
		and RiftToolMagic.REASON_SOUNDS.has(PlayerCast.NOT_NOW) and RiftToolMagic.REASON_SOUNDS.has(SpellAuthority.REFUSED_COOLDOWN),"the four new reasons sound")
