class_name FishFixture
extends RefCounted
## One fish for a test, without a mind and without a band's settling, on the path
## the run is on (FishSpawner.data_path): a Fish node in the world, or a FishBody
## of a spawner of the test's own (fish-manager.md package 6). The tests read
## either by the names they share and take it out with `remove`.

const SPAWNER_NAME := "FixtureFish"

## A fish of `kind` and `form` at `at` under `into`, keeping clear of `player`.
## Null on the data path where it cannot be (a node stays there, inert).
static func make(into: Node, kind: String, form: String, player: Node3D, at: Vector3, size: float = 1.0) -> Variant:
	if not FishSpawner.data_path:
		var fish := Fish.new()
		fish.name = "TestFish"
		fish.configure(kind,form,player,size)
		fish.position = at
		into.add_child(fish)
		return fish
	var spawner := into.get_node_or_null(SPAWNER_NAME) as FishSpawner
	if spawner==null:
		spawner = FishSpawner.new()
		spawner.name = SPAWNER_NAME
		spawner.player = player
		into.add_child(spawner)
	return spawner._keeper().make({"kind":kind,"form":form},{"size":size},at,false)

## `fish` (either) leaves the world.
static func remove(fish: Variant) -> void:
	if not is_instance_valid(fish): return
	if fish is FishBody: (fish as FishBody).retire()
	else: (fish as Node).queue_free()
