class_name RiftweaveProgress
extends RefCounted
## One player's Rissgeflecht (plan progression.md §6.1): the stages set per node,
## free points, the ring each branch has opened by its deed, the turning ring,
## the spells' levels and uses and the equipped spells. Plain data with the
## rules of the prototype (tools/blender_pixel/ui/energy_tree/view/rules.js):
## every change is an intent by id that is checked first, so a host can check
## the same calls (multiplayer-ready). Nothing is saved before the A6 balancing
## (user 2026-10-15); `as_data` is the record a save will hold then.
## Not yet modelled: casting, a spell's level-up and the forms' mastery (A6).

enum State {TAKEN, OPEN, SEALED, DORMANT}

const FIELDS := ["free_points","ring_turn","bonds_open","taken","deeds","spells","equipped"]
## Largest whole number a record may carry (beyond it a JSON float loses whole steps).
const LARGEST := 1<<30

var tree: RiftweaveTree
var element := ""
var free := 0
var ring_turn := 0
var bonds_open: Array = []
## node id -> stages set (1..its stage count)
var taken: Dictionary = {}
## branch id -> the highest ring open (1..rings)
var deeds: Dictionary = {}
## spell id -> {"level": int, "uses": int}
var spells: Dictionary = {}
var equipped: Array = []

## A player's state from a record, or null when the record breaks a rule
## (external input fails closed: a field of the wrong type, unknown ids,
## stages beyond a node's, more points than the tree has stages, a ring outside
## the tree, spells equipped against the slots or twice in one form).
static func from_data(source: RiftweaveTree, value: Variant, player_element: String) -> RiftweaveProgress:
	if source==null or not source.valid or not value is Dictionary or value.size()!=FIELDS.size(): return null
	for field: String in FIELDS:
		if not value.has(field): return null
	if not value.taken is Dictionary or not value.deeds is Dictionary or not value.spells is Dictionary \
			or not value.equipped is Array or not value.bonds_open is Array:
		return null
	var out := RiftweaveProgress.new()
	out.tree = source
	out.element = player_element
	out.free = _count(value.free_points)
	out.ring_turn = _count(value.ring_turn)
	if out.free<0 or out.ring_turn<0 or out.ring_turn>=source.branches.size(): return null
	for id: Variant in value.taken:
		var rank := _count(value.taken[id])
		if not id is String or not source.has_node_id(id) or rank<1 or rank>source.stages(id): return null
		out.taken[id] = rank
	if out.free+out.spent()>source.total_stages(): return null
	if value.deeds.size()!=source.branches.size(): return null
	for index in source.branches.size():
		var ring := _count(value.deeds.get(source.branch_id(index)))
		if ring<1 or ring>source.rings: return null
		out.deeds[source.branch_id(index)] = ring
	for id: Variant in value.spells:
		var entry: Variant = value.spells[id]
		if not id is String or not source.spells.has(id) or not entry is Dictionary or entry.size()!=2: return null
		var level := _count(entry.get("level"))
		var uses := _count(entry.get("uses"))
		if level<1 or level>out.max_level() or uses<0: return null
		out.spells[id] = {"level":level,"uses":uses}
	for bond: Variant in value.bonds_open:
		if not bond is String or bond in out.bonds_open: return null
		out.bonds_open.append(bond)
	for id: Variant in value.equipped:
		if not id is String: return null
		out.equipped.append(id)
	if not out.rooted(out.taken): return null
	var kept := out.equipped.duplicate()
	out.enforce_slots()
	var forms := kept.map(func(id: String) -> String: return String(source.spells[id].form) if source.spells.has(id) else "")
	if out.equipped!=kept or forms.size()!=_distinct(forms): return null   # one spell per casting form
	return out

## A whole number from a record (JSON gives floats), or -1 for anything else.
static func _count(value: Variant) -> int:
	if value is int: return value
	if value is float and value==roundf(value) and absf(value)<float(LARGEST): return int(value)
	return -1

static func _distinct(values: Array) -> int:
	var seen := {}
	for value: Variant in values: seen[value] = true
	return seen.size()

func as_data() -> Dictionary:
	return {"free_points":free,"ring_turn":ring_turn,"bonds_open":bonds_open.duplicate(),"taken":taken.duplicate(),
		"deeds":deeds.duplicate(),"spells":spells.duplicate(true),"equipped":equipped.duplicate()}

# ---- nodes: stages, roots, rings ------------------------------------------------

## Roots start at the core: it counts as set.
func rank(id: String) -> int:
	return 1 if id==RiftweaveTree.CORE else int(taken.get(id,0))

func spent() -> int:
	var total := 0
	for id: String in taken: total += int(taken[id])
	return total

## A root reaches a node from any set parent; a seam needs both its branches.
func reached(id: String) -> bool:
	var parents: Array = tree.node(id).get("from",[])
	var hits := parents.filter(func(parent: Variant) -> bool: return rank(String(parent))>0)
	return hits.size()==parents.size() if tree.node(id).get("kind")==RiftweaveTree.SEAM else not hits.is_empty()

## The deeds a node still waits for: [{"branch": index, "ring": n}] per branch
## whose ring is not open yet. A branch without a deed entry has only its first
## ring open (the safe side; rules.js would open every ring, but a record from
## from_data always carries every branch).
func closed_rings(id: String) -> Array:
	var ring := tree.ring_of(id)
	var out: Array = []
	for index: Variant in tree.branches_of(id):
		if ring>int(deeds.get(tree.branch_id(int(index)),1)): out.append({"branch":int(index),"ring":ring})
	return out

func ring_open(id: String) -> bool:
	return closed_rings(id).is_empty()

func node_state(id: String) -> State:
	if rank(id)>0: return State.TAKEN
	if not reached(id): return State.DORMANT
	return State.OPEN if ring_open(id) else State.SEALED

## A node no root reaches yet stays in rune script.
func revealed(id: String) -> bool:
	return node_state(id)!=State.DORMANT

## The root from `parent` to `id` is grown: both ends are set.
func grown(id: String, parent: String) -> bool:
	return rank(parent)>0 and rank(id)>0

func can_take(id: String) -> bool:
	return tree.has_node_id(id) and free>0 and rank(id)<tree.stages(id) and reached(id) and ring_open(id)

func take(id: String) -> bool:
	if not can_take(id): return false
	taken[id] = rank(id)+1
	free -= 1
	return true

## A stage goes back while every other set node keeps its roots.
func can_refund(id: String) -> bool:
	var current := rank(id)
	if current==0 or not tree.has_node_id(id): return false
	if current>1: return true
	var without := taken.duplicate()
	without.erase(id)
	return rooted(without)

func refund(id: String) -> bool:
	if not can_refund(id): return false
	taken[id] = rank(id)-1
	if taken[id]==0: taken.erase(id)
	free += 1
	enforce_slots()   # a spell goes with its node, a slot with the core's rank
	return true

## Every set node is reached from the core through set nodes only.
func rooted(chosen: Dictionary) -> bool:
	var alive := {}
	var grew := true
	while grew:
		grew = false
		for id: String in chosen:
			if alive.has(id): continue
			var parents: Array = tree.node(id).get("from",[])
			var alive_parents := parents.filter(func(parent: Variant) -> bool: return parent==RiftweaveTree.CORE or alive.has(parent))
			var ok := alive_parents.size()==parents.size() if tree.node(id).get("kind")==RiftweaveTree.SEAM else not alive_parents.is_empty()
			if ok:
				alive[id] = true
				grew = true
	return alive.size()==chosen.size()

# ---- core and turning ring --------------------------------------------------------

## The core rises by itself with the stages set (1-based rank).
func core_rank() -> int:
	var total := spent()
	return tree.core_ranks.filter(func(entry: Dictionary) -> bool: return total>=int(entry.at)).size()

func core() -> Dictionary:
	return tree.core_ranks[core_rank()-1]

func turn_ring(steps: int) -> void:
	var count := tree.branches.size()
	ring_turn = ((ring_turn+steps)%count+count)%count

## The branch each active lens points at (the core's rank sets how many).
func lens_branches() -> Array:
	var count := tree.branches.size()
	return tree.lenses.slice(0,int(core().lenses)).map(func(seat: Variant) -> int: return (int(seat)+ring_turn)%count)

# ---- spells -----------------------------------------------------------------------

func max_level() -> int:
	return tree.spell_levels.size()+1

## Known through its node, as the element's own spell, or found in the world.
func known(id: String) -> bool:
	if not tree.spells.has(id): return false
	var source: Dictionary = tree.spells[id].source
	if source.has("node"): return rank(String(source.node))>0
	if source.has("element"): return String(source.element)==element
	return spells.has(id)

func spell_level(id: String) -> int:
	return int(spells.get(id,{"level":1}).level) if known(id) else 0

func spell_uses(id: String) -> int:
	return int(spells.get(id,{"uses":0}).uses)

## The uses the next level needs, or -1 at the last level.
func uses_needed(id: String) -> int:
	var level := spell_level(id)
	return int(tree.spell_levels[level-1].uses) if level>=1 and level-1<tree.spell_levels.size() else -1

## The element's own spell lies in the tool's Element mode and takes no slot.
func in_element_mode(id: String) -> bool:
	if not tree.spells.has(id): return false
	var source: Dictionary = tree.spells[id].source
	return source.has("element") and String(source.element)==element

func slots() -> int:
	return int(core().slots)

## Equipped spells stay within what is known and within the core's slots.
func enforce_slots() -> void:
	equipped = equipped.filter(func(id: String) -> bool: return known(id) and not in_element_mode(id)).slice(0,slots())
