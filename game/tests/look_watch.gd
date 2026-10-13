extends RefCounted
## Reads every node that comes into the tree for a look the engine generates
## a shader for and the catalogue does not hold (GeneratedLooks), a frame
## after it came: what a creature, its fling or its effect shows compiles at
## its first draw in play when it is missing there. A test that brings
## creatures into the tree makes one at its start and checks `missing` at
## its end; the entries name the node and the line to add to the catalogue.

## The looks not held: the entry to add -> where it was seen.
var missing := {}
var _added: Array[Node] = []

func _init(tree: SceneTree) -> void:
	tree.node_added.connect(_note)
	tree.process_frame.connect(_read)

func _note(node: Node) -> void:
	_added.append(node)

func _read() -> void:
	for node: Node in _added:
		if not is_instance_valid(node): continue
		for entry: String in GeneratedLooks.unknown_of(node): missing[entry.get_slice(": ",1)] = entry
	_added.clear()

## The missing looks as one line for a check's message.
func named() -> String:
	return "; ".join(PackedStringArray(missing.values()))
