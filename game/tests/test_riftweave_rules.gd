extends SceneTree
## The Rissgeflecht's data and rules, headless and without a scene (plan
## progression.md §6.1, §6.2; the prototype's rules.js):
##   * the game's copy of the tree loads, and malformed data fails closed;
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
	check(RiftweaveTree.text(tree.node("shape.bridge").name,"en")=="Rift Bridge","texts in every language")
	check(not RiftweaveTree.from_data(null).valid,"no data: invalid")
	var broken: Dictionary = tree_copy(tree)
	broken.nodes["shape.lasso"].from = ["shape.nowhere"]
	check(not RiftweaveTree.from_data(broken).valid,"a parent that does not exist: invalid")
	var no_branch: Dictionary = tree_copy(tree)
	no_branch.nodes["shape.lasso"].branch = 9
	check(not RiftweaveTree.from_data(no_branch).valid,"a branch that does not exist: invalid")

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
	}
	for name: String in cases:
		var record: Dictionary = good.duplicate(true)
		cases[name].call(record)
		check(RiftweaveProgress.from_data(tree,record,ELEMENT)==null,"refused: %s" % name)
