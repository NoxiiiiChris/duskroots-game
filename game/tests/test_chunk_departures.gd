extends SceneTree
## Chunks leave in two steps (ChunkDepartures, 2026-10-16): a leaving body is
## out of the tree, its groups and the physics space at once, and freed
## PER_FRAME a frame; whatever waits is freed by a drain and when the
## departures themselves are released; GeneratedWorld hands every leaving
## chunk to them, steps them before its fallback return and drains them when
## it falls back or shuts (driven through the world's own calls, Codex's read
## s: a search of the source proved no call). Headless:
## Godot --headless --path game --script res://tests/test_chunk_departures.gd

## Bodies a crossing of a chunk border lets go at once (the ring's trailing row).
const ROW := 6
const GROUP := &"departure_probe"

var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

## A chunk's body as the world builds it, enough for the checks: a collision shape and a prop in a group.
func _body(index: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Chunk%d" % index
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	var prop := Node3D.new()
	prop.add_to_group(GROUP)
	body.add_child(prop)
	return body

func steps() -> void:
	var parent := Node3D.new()
	root.add_child(parent)
	var bodies: Array[StaticBody3D] = []
	for index in range(ROW):
		var body := _body(index)
		parent.add_child(body)
		bodies.append(body)
	await process_frame
	var departures := ChunkDepartures.new()
	for body: StaticBody3D in bodies: departures.leave(parent,body)
	check(bodies.all(func(body: StaticBody3D) -> bool: return is_instance_valid(body) and not body.is_inside_tree()),"a leaving body is out of the tree at once, not yet freed")
	check(get_nodes_in_group(GROUP).is_empty(),"its props leave their groups in the same frame")
	check(bodies.all(func(body: StaticBody3D) -> bool: return not PhysicsServer3D.body_get_space(body.get_rid()).is_valid()),"its collision leaves the physics space in the same frame")
	check(departures.waiting()==ROW,"all %d wait to be freed" % ROW)
	departures.step()
	check(not is_instance_valid(bodies[0]) and is_instance_valid(bodies[1]) and departures.waiting()==ROW-ChunkDepartures.PER_FRAME,"a step frees %d body, the first one" % ChunkDepartures.PER_FRAME)
	departures.step()
	departures.drain()
	check(bodies.all(func(body: Variant) -> bool: return not is_instance_valid(body)) and departures.waiting()==0,"a drain frees every body still waiting")
	# Released with bodies waiting (the world freed while parked): they go with it.
	var kept: Array[StaticBody3D] = []
	var released := ChunkDepartures.new()
	for index in range(2):
		var body := _body(ROW+index)
		parent.add_child(body)
		kept.append(body)
		released.leave(parent,body)
	released = null
	check(kept.all(func(body: Variant) -> bool: return not is_instance_valid(body)),"released departures free what still waited")
	parent.free()

## GeneratedWorld hands every leaving chunk to its departures and never frees
## a chunk body in its eviction frame; its _process steps them, also once it
## fell back; a shut and a fallback free what waits. The world stays out of
## the tree: its _ready would start a world.
func world_flow() -> void:
	var world := GeneratedWorld.new()
	world.cover = GroundCoverField.new()
	var bootstrap := StaticBody3D.new()
	bootstrap.name = "BootstrapSurface"
	world.add_child(bootstrap)
	var evicted: Array[String] = []
	world.chunk_evicted.connect(func(key: String) -> void: evicted.append(key))
	var leaving: Array[StaticBody3D] = []
	for index in range(ROW): leaving.append(_resident(world,"overworld/%d,0" % index))
	for index in range(ROW): world._detach("overworld/%d,0" % index)
	check(leaving.all(func(body: StaticBody3D) -> bool: return is_instance_valid(body) and body.get_parent()==null) and world.terrain.is_empty(),"_detach takes a body out of the world at once and frees none of them")
	check(evicted.size()==ROW and world.departures.waiting()==ROW,"every eviction is told and its body waits in the departures")
	# Fallen back, the world's frame returns before streaming (no runtime here): the step comes first.
	world.status = "FAILED_FALLBACK"
	world._process(0.0)
	check(not is_instance_valid(leaving[0]) and is_instance_valid(leaving[1]),"the world's frame frees one body, the first")
	world._process(0.0)
	check(not is_instance_valid(leaving[1]) and world.departures.waiting()==ROW-2,"the next frame the next one")
	world.shut()
	check(leaving.all(func(body: Variant) -> bool: return not is_instance_valid(body)) and world.departures.waiting()==0,"a shut frees every body still waiting")
	var late := _resident(world,"overworld/9,0")
	world._detach("overworld/9,0")
	world.fail("departure test")
	check(not is_instance_valid(late) and world.departures.waiting()==0,"a fallback frees every body still waiting")
	world.cover.free()
	world.free()

## A resident chunk of the bare world: its body under the world, by key.
func _resident(world: GeneratedWorld, key: String) -> StaticBody3D:
	var body := _body(world.terrain.size()+ROW*3)
	world.add_child(body)
	world.terrain[key] = body
	return body

func run() -> void:
	await steps()
	world_flow()
	print("CHUNK DEPARTURES: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
