extends SceneTree
## Creature reactions (Documentation/plan/speech-bubbles.md §5, §6): one
## shared Creature.react for every mob, Elemental and Ancient, refused for an
## emote not in EmoteTable, inside the emote's cooldown and inside the gap
## after any reaction; its bubble stands over the creature's head (its bar's
## height, else its collision shape's top). Guard: every class that extends
## Creature inherits react and keeps no copy of its own, every react("...")
## a kind calls and every state table of a fragment mob names a known emote,
## and a table names only states its kind has.

const ENTITY_SCRIPTS := "res://scripts/entities"
const EXTRA_SCRIPTS: Array[String] = ["res://scripts/gameplay/slime_motion.gd"]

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
	_check_cooldown()
	_check_head()
	_check_kinds()
	_check_calls()
	await process_frame
	print("CREATURE REACT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_cooldown() -> void:
	var creature := Creature.new()
	var heard: Array[String] = []
	creature.reacted.connect(func(id: String) -> void: heard.append(id))
	check(not creature.react("not_an_emote",0),"an emote not in the table is refused")
	check(creature.react("alert",1000) and heard==["alert"],"a known emote shows and is told")
	check(not creature.react("alert",1500),"the same emote waits for its cooldown")
	check(not creature.react("question",1500),"any other waits for the gap after a reaction")
	check(creature.react("question",1000+roundi(Creature.REACT_GAP_SECONDS*1000.0)),"after the gap another emote shows")
	var again := 1000+roundi(EmoteTable.cooldown("alert")*1000.0)
	check(not creature.react("alert",again-1) and creature.react("alert",again),"the same emote shows again after its cooldown")
	var bubbles := OverheadBubbles.of(creature,-1.0,false)
	check(bubbles!=null and is_equal_approx(bubbles.head,creature.head_height()),"its bubble stands over its head")
	creature.free()

func _check_head() -> void:
	var bare := Creature.new()
	check(is_equal_approx(bare.head_height(),OverheadBubbles.DEFAULT_HEAD),"a creature without a shape or a named head gets the default head")
	var shaped := Creature.new()
	var held := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.2
	capsule.radius = 0.3
	held.shape = capsule
	held.position.y = 0.6
	shaped.add_child(held)
	check(is_equal_approx(shaped.head_height(),1.2),"else its collision shape's top (%.2f)" % shaped.head_height())
	var record := Entity.new()
	root.add_child(shaped)
	MobBars.show_creature(record,shaped,0.7,Callable())
	check(is_equal_approx(shaped.head_height(),0.7),"its bar's head is its bubble's head")
	bare.free()
	shaped.queue_free()

## Every global class whose base chain reaches Creature.
func _creature_classes() -> Array[Dictionary]:
	var by_name := {}
	for entry: Dictionary in ProjectSettings.get_global_class_list(): by_name[str(entry["class"])] = entry
	var out: Array[Dictionary] = []
	for entry: Dictionary in by_name.values():
		var base := str(entry["base"])
		var guard := 0
		while by_name.has(base) and base!="Creature" and guard<16:
			base = str(by_name[base]["base"])
			guard += 1
		if base=="Creature" and str(entry["class"])!="Creature": out.append(entry)
	return out

func _check_kinds() -> void:
	var kinds := _creature_classes()
	var names: Array[String] = []
	for entry: Dictionary in kinds: names.append(str(entry["class"]))
	for wanted: String in ["SlimeMotion","Moosling","Fadenfuchs","FragmentMob","Glutkaefer","Eisschnepfe","Kieselmolch","Hohlspinne",
			"Glimmfalter","Erzknacker","ElementalActor","AncientActor"]:
		check(wanted in names,"%s is a Creature and so reacts the one way" % wanted)
	var copies: Array[String] = []
	for entry: Dictionary in kinds:
		var source := FileAccess.get_file_as_string(str(entry["path"]))
		if source.contains("func react(") or source.contains("signal reacted") or source.contains("var _react_ready"): copies.append(str(entry["class"]))
	check(copies.is_empty(),"no kind keeps a copy of react or its cooldown %s" % [copies])
	# The tables are read from the kinds' sources: an instance of a kind holds
	# shared render resources until the app ends, which a test should not make.
	var base_source := FileAccess.get_file_as_string("res://scripts/entities/mobs/fragment_mob.gd")
	var table := RegEx.create_from_string("reactions = (\\{[^}]*\\})")
	var bad_tables: Array[String] = []
	var tables := 0
	for entry: Dictionary in kinds:
		var script: Script = load(str(entry["path"]))
		if script==null or not _extends(script,"FragmentMob") or str(entry["class"])=="FragmentMob": continue
		var source := FileAccess.get_file_as_string(str(entry["path"]))
		var found := table.search(source)
		var parsed: Variant = JSON.parse_string(found.get_string(1)) if found!=null else null
		if not (parsed is Dictionary):
			bad_tables.append("%s: no reactions table" % entry["class"])
			continue
		tables += 1
		for state: String in parsed:
			var emote := str(parsed[state])
			var has_state := false
			for text: String in [source,base_source]: has_state = has_state or text.contains("func _tick_%s(" % state) or text.contains("func _enter_%s(" % state)
			if not EmoteTable.has(emote) or not has_state: bad_tables.append("%s: %s -> %s" % [entry["class"],state,emote])
	check(tables==6 and bad_tables.is_empty(),"the six fragment kinds name known emotes for states they have (%d tables) %s" % [tables,bad_tables])

func _extends(script: Script, class_id: String) -> bool:
	var at := script
	while at!=null:
		if at.get_global_name()==class_id: return true
		at = at.get_base_script()
	return false

## Every react("...") a creature script calls names an emote of the table.
func _check_calls() -> void:
	var files: Array[String] = []
	_collect(ENTITY_SCRIPTS,files)
	files.append_array(EXTRA_SCRIPTS)
	var calls := RegEx.create_from_string("react\\(\"([a-z_]+)\"\\)")
	var unknown: Array[String] = []
	var count := 0
	for path: String in files:
		for found: RegExMatch in calls.search_all(FileAccess.get_file_as_string(path)):
			count += 1
			if not EmoteTable.has(found.get_string(1)): unknown.append("%s: %s" % [path.get_file(),found.get_string(1)])
	check(count>=20 and unknown.is_empty(),"every reaction a kind calls is a known emote (%d calls) %s" % [count,unknown])

func _collect(dir: String, out: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"): out.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir): _collect(dir.path_join(sub),out)
