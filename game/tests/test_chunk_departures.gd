extends SceneTree
## Chunks leave in two steps (ChunkDepartures, 2026-10-16): a leaving body is
## out of the tree, its groups and the physics space at once, and freed
## PER_FRAME a frame; whatever waits is freed by a drain and when the
## departures themselves are released; GeneratedWorld hands every leaving
## chunk to them, steps them before its fallback return and drains them when
## it falls back or shuts. Headless:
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

## GeneratedWorld hands every leaving chunk to its departures and never frees a chunk body in its eviction frame.
func wiring() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/world/generated_world.gd")
	var detach := source.substr(source.find("func _detach("),source.find("func terrain_ray(")-source.find("func _detach("))
	check(detach.contains("departures.leave(self,body)") and not detach.contains("body.queue_free()"),"_detach hands the body to the departures")
	var process := source.substr(source.find("func _process("),200)
	check(process.find("departures.step()")>=0 and process.find("departures.step()")<process.find("FAILED_FALLBACK"),"the world steps its departures before its fallback return")
	var fail := source.substr(source.find("func fail("),source.find("static func _wait(")-source.find("func fail("))
	var shut := source.substr(source.find("func shut("),400)
	check(fail.contains("departures.drain()") and shut.contains("departures.drain()"),"a fallback and a shut free what waits")

func run() -> void:
	await steps()
	wiring()
	print("CHUNK DEPARTURES: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
