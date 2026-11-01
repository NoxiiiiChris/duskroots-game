extends SceneTree
## The Rissgeflecht's data and rules, headless and without a scene (plan
## progression.md §6.1, §6.2; the prototype's rules.js):
##   * the game's copy of the tree loads, and malformed data fails closed;
##   * a spell's texts show its numbers from combat.json (placeholders);
##   * the sample state loads and round-trips;
##   * a node opens when any parent is set, a seam when both are, a ring by
##     its branch's deed; a node no root reaches stays in runes;
##   * a stage costs a point and goes back while every other node keeps its
##     roots; a keystone's spell leaves the slots with its node;
##   * records that break a rule are refused.

const ELEMENT := "nature"

var checks := 0
var failures := 0

func _initialize() -> void:
	var tree := RiftweaveTree.load_default()
	_data(tree)
	_sample(tree)
	_growth(tree)
	_refund(tree)
	_records(tree)
	print("RIFTWEAVE RULE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _sample_state(tree: RiftweaveTree) -> RiftweaveProgress:
	return RiftweaveProgress.from_data(tree,tree.sample_progress,ELEMENT)

func _data(tree: RiftweaveTree) -> void:
	check(tree.valid,"the game's copy of the tree loads (%s)" % tree.problem)
	check(tree.art=="v1" and tree.branches.size()==6 and tree.nodes.size()==42,"six branches and 42 nodes for art v1")
	check(tree.node("seam.resonance|shape").kind==RiftweaveTree.SEAM,"the sixth seam is a node")
	check(RiftweaveTree.text(tree.node("shape.bridge").name,"en")=="Rift Bridge" and RiftweaveTree.text(tree.node("shape.bridge").name,"de")=="Rissbrücke",
		"texts in every language")
	check(tree.total_stages()==84+6,"the tree's stages: 84 of the nodes and one per seam")
	var flame := RiftweaveProgress.from_data(tree,tree.sample_progress,"flame")
	check(flame!=null and flame.in_element_mode("ember_breath") and flame.known("ember_breath"),"the element's own spell is known and lies in the Element mode")
	# Regression 2026-10-15: with no element yet, every spell without one counted as the element's own.
	var bare := RiftweaveProgress.from_data(tree,tree.sample_progress,"")
	check(bare!=null and not bare.in_element_mode("rift_bridge") and "rift_bridge" in bare.equipped,"a player without an element keeps the node's spells in the slots")
	check(not RiftweaveTree.from_data(null).valid,"no data: invalid")
	var broken: Dictionary = tree_copy(tree)
	broken.nodes["shape.lasso"].from = ["shape.nowhere"]
	check(not RiftweaveTree.from_data(broken).valid,"a parent that does not exist: invalid")
	var no_branch: Dictionary = tree_copy(tree)
	no_branch.nodes["shape.lasso"].branch = 9
	check(not RiftweaveTree.from_data(no_branch).valid,"a branch that does not exist: invalid")
	var broken_core: Dictionary = tree_copy(tree)
	broken_core.core[1].erase("slots")
	check(not RiftweaveTree.from_data(broken_core).valid,"a core rank without slots: invalid")
	var broken_spell: Dictionary = tree_copy(tree)
	broken_spell.spells["rift_bridge"].source = "shape.bridge"
	check(not RiftweaveTree.from_data(broken_spell).valid,"a spell whose source is no object: invalid")
	var broken_ring: Dictionary = tree_copy(tree)
	broken_ring.nodes["shape.lasso"].ring = {"x":1}
	check(not RiftweaveTree.from_data(broken_ring).valid,"a ring that is no number: invalid")
	# A spell's numbers come from its combat data (user 2026-10-21: one source).
	var discharge := SpellBook.spec("discharge")
	var text_de := RiftweaveTree.text(tree.spell("discharge").text,"de")
	var text_en := RiftweaveTree.text(tree.spell("discharge").text,"en")
	check(not "{" in text_de and not "{" in text_en and ("%s m" % SpellText.number(discharge.value("length_m"),"de")) in text_de
		and ("hold %s second" % SpellText.number(discharge.value("charge_s"),"en")) in text_en,"a spell's texts show its combat numbers")
	check(("%s m" % SpellText.number(SpellBook.spec("break_wave").value("radius_m"),"en")) in RiftweaveTree.text(tree.spell("break_wave").text,"en"),
		"Bruchwelle's ring shows its combat radius")
	var unknown_number: Dictionary = tree_copy(tree)
	unknown_number.spells["discharge"].text.de += " {no_such_value}"
	check(not RiftweaveTree.from_data(unknown_number).valid,"a number the combat data lacks: invalid")

func tree_copy(tree: RiftweaveTree) -> Dictionary:
	var resource: JSON = load(RiftweaveTree.PATH)
	return resource.data.duplicate(true)

func _sample(tree: RiftweaveTree) -> void:
	var state := _sample_state(tree)
	check(state!=null,"the sample state loads")
	if state==null: return
	check(state.as_data()==RiftweaveProgress.from_data(tree,state.as_data(),ELEMENT).as_data(),"the record round-trips")
	check(state.node_state("shape.bridge")==RiftweaveProgress.State.TAKEN,"a set keystone is taken")
	check(state.node_state("shape.span")==RiftweaveProgress.State.OPEN,"a node below a set parent in an open ring is open")
	check(state.node_state("body.tough")==RiftweaveProgress.State.DORMANT and not state.revealed("body.tough"),"a node no root reaches stays in runes")
	check(state.known("rift_bridge") and state.spell_level("rift_bridge")==2,"a keystone's spell is known with its level")

func _growth(tree: RiftweaveTree) -> void:
	var state := _sample_state(tree)
	var free := state.free
	check(state.take("shape.span") and state.rank("shape.span")==1 and state.free==free-1,"a stage costs a point")
	check(state.grown("shape.span","shape.lasso"),"the root from a set parent to a set node is grown")
	check(not state.take("body.tough"),"a dormant node cannot be taken")
	# a ring opens by its branch's deed
	var sealed := ""
	for id: String in tree.nodes:
		if state.reached(id) and not state.ring_open(id) and state.rank(id)==0: sealed = id
	check(sealed!="" and state.node_state(sealed)==RiftweaveProgress.State.SEALED and not state.can_take(sealed),"a reached node in a closed ring is sealed")
	# a seam needs both its branches
	var seam := "seam.dissolve|fight"
	var parents: Array = tree.node(seam).from
	var one := {}
	one[parents[0]] = 1
	var lone := RiftweaveProgress.new()
	lone.tree = tree
	lone.taken = one
	check(not lone.reached(seam),"a seam is not reached from one branch")
	one[parents[1]] = 1
	check(lone.reached(seam),"a seam is reached from both branches")
	state.free = 0
	check(not state.can_take("shape.layers"),"no point, no stage")

func _refund(tree: RiftweaveTree) -> void:
	var state := _sample_state(tree)
	check(state.rank("shape.lasso")==1 and state.can_refund("shape.lasso"),"a last stage goes back while its children have other roots (the bridge grows from both)")
	check(state.take("shape.span") and not state.can_refund("shape.lasso"),"a last stage stays while a child has no other root")
	check(state.refund("shape.span") and state.rank("shape.span")==0,"the child's stage goes back first")
	check("rift_bridge" in state.equipped,"the sample equips the bridge")
	var free := state.free
	check(state.refund("shape.bridge") and state.free==free+1,"a keystone's stage goes back")
	check(not ("rift_bridge" in state.equipped) and not state.known("rift_bridge"),"its spell leaves the slots with it")

func _records(tree: RiftweaveTree) -> void:
	var good: Dictionary = tree.sample_progress
	var cases := {
		"an unknown node": func(record: Dictionary) -> void: record.taken["shape.nowhere"] = 1,
		"more stages than the node has": func(record: Dictionary) -> void: record.taken["shape.bridge"] = 9,
		"a node without roots": func(record: Dictionary) -> void: record.taken["body.tough"] = 1,
		"a ring outside the tree": func(record: Dictionary) -> void: record.deeds["shape"] = 9,
		"negative points": func(record: Dictionary) -> void: record.free_points = -1,
		"an equipped spell nobody knows": func(record: Dictionary) -> void: record.equipped = ["glide"],
		"a missing field": func(record: Dictionary) -> void: record.erase("deeds"),
		"a field too many": func(record: Dictionary) -> void: record["cheat"] = true,
		"a turning ring beyond the branches": func(record: Dictionary) -> void: record.ring_turn = 6,
		"two spells of one casting form": func(record: Dictionary) -> void: record.equipped = ["rift_bridge","reshape"],
		"a spell level above the last": func(record: Dictionary) -> void: record.spells["rift_bridge"] = {"level":9,"uses":0},
		"negative uses": func(record: Dictionary) -> void: record.spells["rift_bridge"] = {"level":1,"uses":-1},
		"points as text": func(record: Dictionary) -> void: record.free_points = "5",
		"half a stage": func(record: Dictionary) -> void: record.taken["shape.reach"] = 1.5,
		"a stage as an object": func(record: Dictionary) -> void: record.taken["shape.reach"] = {"x":1},
		"more points than the tree has stages": func(record: Dictionary) -> void: record.free_points = 999,
		"a deed for an unknown branch": func(record: Dictionary) -> void: record.deeds["nowhere"] = 1,
		"a bond twice": func(record: Dictionary) -> void: record.bonds_open = ["nature","nature"],
	}
	for name: String in cases:
		var record: Dictionary = good.duplicate(true)
		cases[name].call(record)
		check(RiftweaveProgress.from_data(tree,record,ELEMENT)==null,"refused: %s" % name)
