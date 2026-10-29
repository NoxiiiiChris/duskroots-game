extends SceneTree
## A creature's body enters the world at its place (ActorContact.enter and
## hold_place, 2026-10-14): GodotPhysics3D takes a kinematic body's first
## transform at once and every later one as the motion of its next step, so a
## body added at the world's origin and placed after swept its shapes over the
## whole way, and its second motion test took 4 to 8 ms. Headless, no world:
##   * a body entered through ActorContact.enter is registered where it
##     stands and is not noted;
##   * a body placed after it entered has its physics body put in place at
##     its first settle, before any physics step, and its script is noted in
##     ActorContact.placed_late (what a new creature's spawn path cannot pass
##     by: the settle is every creature's);
##   * a teleport followed by reset() brings the physics body along at once;
##   * a body moved by less than PLACEMENT_SLACK_M is left to its step;
##   * the watcher (PlacementWatch, 2026-10-15 after Codex's read k1) ticks
##     after every other node: it brings the player's physics body along any
##     placement, unnoted, and a creature's moved without reset, noted;
##   * a creature moved after the watcher's tick (a deferred set) is swept by
##     the step, and the next tick's look back notes it.

## Far from the world's origin, as a spawn in play is (m).
const FAR := Vector3(140.0,3.0,-90.0)
const RADIUS := 0.3
const HEIGHT := 1.0
## One physics tick (s; the rate of project.godot physics/common, PhysicsRate).
const TICK := 1.0/30.0
## A small move, under the slack (m).
const NUDGE := Vector3(0.3,0.0,0.2)

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## A kinematic body with a capsule, not in the tree yet.
func _body() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	shape.shape = capsule
	body.add_child(shape)
	return body

## Where the physics server holds the body now.
static func _server(body: CharacterBody3D) -> Vector3:
	return (PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D).origin

## No ground below: the body stays at its height.
static func _no_ground(_x: float, _z: float, _from_y: float) -> Dictionary:
	return {}

func run() -> void:
	var stage := Node3D.new()
	stage.name = "Stage"
	root.add_child(stage)
	ActorContact.placed_late.clear()
	# Entered through enter: registered where it stands, nothing noted.
	var entered := _body()
	ActorContact.enter(stage,entered,FAR)
	var contact := ActorContact.new(entered,RADIUS,_no_ground)
	check(_server(entered).is_equal_approx(FAR) and entered.global_position.is_equal_approx(FAR),"a body entered through enter is registered where it stands")
	contact.settle(TICK)
	check(ActorContact.placed_late.is_empty(),"and it is not noted (%s)" % ", ".join(ActorContact.placed_late))
	# Added at the origin and placed after: held in place at its first settle.
	var late := _body()
	stage.add_child(late)
	var late_contact := ActorContact.new(late,RADIUS,_no_ground)
	late.global_position = FAR
	check(_server(late).is_equal_approx(Vector3.ZERO),"a kinematic body placed after it entered stays at the origin on the server until a step (the engine's rule)")
	late_contact.settle(TICK)
	check(_server(late).is_equal_approx(late.global_position),"its first settle puts its physics body where it stands, before any step (%s)" % str(_server(late)))
	check(ActorContact.placed_late.size()==1,"and it is noted as placed after it entered (%s)" % ", ".join(ActorContact.placed_late))
	# A teleport followed by reset: the physics body comes along at once.
	var to := FAR+Vector3(-60.0,0.0,45.0)
	late.global_position = to
	late_contact.reset()
	check(_server(late).is_equal_approx(to),"a teleport and reset bring the physics body along at once (%s)" % str(_server(late)))
	# A small move is the step's: left as it is.
	var before := _server(entered)
	entered.global_position = FAR+NUDGE
	contact.reset()
	check(_server(entered).is_equal_approx(before),"a move under the slack is left to the next step")
	# The watcher: after every other node's tick, a watched body's physics body follows any placement.
	var watch := PlacementWatch.of(stage)
	check(watch.process_physics_priority==PlacementWatch.TICK_PRIORITY and PlacementWatch.TICK_PRIORITY>0,"the watcher ticks after every other node")
	var player := _body()
	stage.add_child(player)
	PlacementWatch.follow(player,false)
	ActorContact.placed_late.clear()
	player.global_position = FAR
	watch._physics_process(TICK)
	check(_server(player).is_equal_approx(FAR),"the player's physics body follows a placement before the server's step (%s)" % str(_server(player)))
	check(ActorContact.placed_late.is_empty(),"and the player's placements are not noted (%s)" % ", ".join(ActorContact.placed_late))
	# A creature moved far without reset, after its first settle: held by the watcher and noted.
	var away := FAR+Vector3(80.0,0.0,-30.0)
	entered.global_position = away
	watch._physics_process(TICK)
	check(_server(entered).is_equal_approx(away),"a creature moved without reset has its physics body put in place by the watcher (%s)" % str(_server(entered)))
	check(ActorContact.placed_late.size()==1,"and it is noted (%s)" % ", ".join(ActorContact.placed_late))
	# A creature moved after the watcher's tick: the step sweeps it, the next tick's look back notes it.
	ActorContact.placed_late.clear()
	await physics_frame
	await physics_frame
	var after := away+Vector3(-50.0,0.0,70.0)
	var mover := Mover.new()
	mover.body = late
	mover.to = after
	stage.add_child(mover)
	await physics_frame
	await physics_frame
	await physics_frame
	check(_server(late).is_equal_approx(after),"a body moved after the watcher's tick reaches its place by the step (%s)" % str(_server(late)))
	check(ActorContact.placed_late.size()==1,"and the next tick's look back notes it (%s)" % ", ".join(ActorContact.placed_late))
	# Out of the physics tick's signal before anything is freed.
	await process_frame
	for node: Node in [entered,late,player,mover,watch]: node.free()
	stage.free()
	print("ACTOR PLACEMENT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Moves a body after every node's physics tick of its first step, as a
## deferred call, a timer or a tween can.
class Mover extends Node:
	var body: Node3D
	var to := Vector3.ZERO

	func _physics_process(_delta: float) -> void:
		if body==null: return
		body.set_deferred("global_position",to)
		body = null
