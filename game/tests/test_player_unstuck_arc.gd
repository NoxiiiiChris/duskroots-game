extends SceneTree
## The rescue hop's way (PlayerUnstuck; regression, Codex 2026-10-24), on
## static boxes without a world: a hop whose arc is free keeps its clearance;
## under a ceiling too low for the arc it hops flat; with a wall between the
## body and the place, or a ceiling too low even for a flat hop, the place is
## no way out; a body caught in a block may leave it along the arc but never
## enters another one after, nor a wall of the same collider it touches
## while still leaving (a chunk's cliff walls are one collider).

const CAPSULE_RADIUS := 0.32
const CAPSULE_HEIGHT := 1.6
## A ceiling this far over the body's head lets a flat hop pass, not the arc.
const LOW_CEILING_GAP := 0.1
const THIN := 0.1
const TALL := 3.0
## A wall this far along the hop is touched while the body is still in its
## start block (their contact intervals overlap).
const NEAR_WALL := 0.75
const FROM := Vector3.ZERO
const TO := Vector3(1.2,0.0,0.0)

var checks := 0
var failures := 0
var _boxes: Array[StaticBody3D] = []
var _body: CharacterBody3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_body = CharacterBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = PhysicsLayers.GROUND
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	shape.shape = capsule
	shape.position = Vector3.UP*CAPSULE_HEIGHT*0.5
	_body.add_child(shape)
	root.add_child(_body)
	var unstuck := PlayerUnstuck.new(_body)
	await _scene([])
	check(is_equal_approx(unstuck.arc_clearance(FROM,TO,false),PlayerUnstuck.HOP_CLEARANCE),"a free way keeps the hop's arc")
	var low := CAPSULE_HEIGHT+LOW_CEILING_GAP
	await _scene([_box(Vector3(0.6,low+THIN*0.5,0.0),Vector3(4.0,THIN,4.0))])
	check(is_equal_approx(unstuck.arc_clearance(FROM,TO,false),0.0),"under a low ceiling the hop goes flat")
	await _scene([_box(Vector3(0.6,TALL*0.5,0.0),Vector3(THIN,TALL,4.0))])
	check(is_nan(unstuck.arc_clearance(FROM,TO,false)),"a wall between: no way out there")
	await _scene([_box(Vector3(0.6,CAPSULE_HEIGHT-THIN,0.0),Vector3(THIN*2.0,THIN,4.0))])
	check(is_nan(unstuck.arc_clearance(FROM,TO,false)),"a beam too low even for a flat hop: no way out there")
	# Caught in a block round the start, the place beyond it free.
	var block := _box(Vector3.UP*TALL*0.5,Vector3(CAPSULE_RADIUS*2.0,TALL,CAPSULE_RADIUS*2.0))
	await _scene([block])
	check(not is_nan(unstuck.arc_clearance(FROM,TO,true)),"a caught body leaves its block along the arc")
	await _scene([_box(Vector3.UP*TALL*0.5,Vector3(CAPSULE_RADIUS*2.0,TALL,CAPSULE_RADIUS*2.0)),_box(Vector3(0.85,TALL*0.5,0.0),Vector3(THIN,TALL,4.0))])
	check(is_nan(unstuck.arc_clearance(FROM,TO,true)),"once out of its block it never enters another")
	# The block and a wall it reaches before it is out, in one collider.
	await _scene([_compound([[Vector3.UP*TALL*0.5,Vector3(CAPSULE_RADIUS*2.0,TALL,CAPSULE_RADIUS*2.0)],[Vector3(NEAR_WALL,TALL*0.5,0.0),Vector3(THIN,TALL,4.0)]])])
	check(is_nan(unstuck.arc_clearance(FROM,TO,true)),"leaving its block it never passes a wall of the same collider")
	await _scene([_compound([[Vector3.UP*TALL*0.5,Vector3(CAPSULE_RADIUS*2.0,TALL,CAPSULE_RADIUS*2.0)]])])
	check(not is_nan(unstuck.arc_clearance(FROM,TO,true)),"a block in a compound collider is still left")
	print("PLAYER UNSTUCK ARC TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A static box centred at `at` of `size`, on the ground layer.
func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var box := StaticBody3D.new()
	box.collision_layer = PhysicsLayers.GROUND
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	box.add_child(shape)
	box.position = at
	return box

## One static body of several boxes ([centre, size] each): one collider.
func _compound(boxes: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysicsLayers.GROUND
	for spec: Array in boxes:
		var shape := CollisionShape3D.new()
		var cube := BoxShape3D.new()
		cube.size = spec[1]
		shape.shape = cube
		shape.position = spec[0]
		body.add_child(shape)
	return body

## Replaces the boxes with `boxes` and lets the physics space take them.
func _scene(boxes: Array) -> void:
	for box: StaticBody3D in _boxes: box.free()
	_boxes.clear()
	for box: StaticBody3D in boxes:
		root.add_child(box)
		_boxes.append(box)
	await physics_frame
	await physics_frame
