class_name PlacementWatch
extends Node
## Keeps every walking body's physics body where its node stands, once a
## physics tick after every other node's tick and before the server's step
## (the user's word, 2026-10-14: "bruchsicher" for every mob, NPC, Ancient,
## Elemental and the player). GodotPhysics3D takes a kinematic body's later
## transforms as the motion of its next step and sweeps the body's shapes over
## the whole way (ActorContact.PLACEMENT_SLACK_M); a body farther than the
## slack from its server's place is put there at once (ActorContact.hold_body).
## The holds at the contact, the first settle and reset left a creature moved
## without reset, or placed inside another node's tick, to the step's sweep
## (Codex, read k1 of 2026-10-15); this watcher holds every placement made in
## a node's tick or between two ticks. A creature it had to put in place along
## the ground, or one the server's step took farther than the slack (moved
## after this watcher's tick: a deferred call, a timer, a tween), is noted in
## ActorContact.placed_late. The player is placed by many hands on purpose
## (the world's start, the last safe place, a cave's passage, the base): held,
## never noted. With Jolt the mode toggle is no at-once placement (it keeps a
## kinematic body's transform as a target): the holds are GodotPhysics3D's.

## After every node's physics tick but the measuring tools' (tests/frame_phases.gd).
const TICK_PRIORITY := 999999
## Every body watched: each creature's (ActorContact) and the player's.
const GROUP := "placed_bodies"
## A creature's body: a placement after it entered is noted.
const NOTED_META := "placement_noted"
const SHARED_NAME := "PlacementWatch"

## Where each watched creature's node stood after this watcher's last tick
## (its RID -> world position): its server's place after the step.
var _left_at := {}

## Watches `body` from now on; `noted`: a creature, whose placement after it
## entered goes to ActorContact.placed_late.
static func follow(body: CharacterBody3D, noted: bool) -> void:
	body.add_to_group(GROUP)
	if noted: body.set_meta(NOTED_META,true)

## The watcher below `owner`, made on first use.
static func of(owner: Node) -> PlacementWatch:
	var found := owner.get_node_or_null(SHARED_NAME) as PlacementWatch
	if found==null:
		found = PlacementWatch.new()
		found.name = SHARED_NAME
		owner.add_child(found)
	return found

func _ready() -> void:
	process_physics_priority = TICK_PRIORITY
	# A placement while the game is paused is held at the first step after it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().physics_frame.connect(look_back)

func _exit_tree() -> void:
	if get_tree().physics_frame.is_connected(look_back): get_tree().physics_frame.disconnect(look_back)
	_left_at.clear()

## At a tick's start, before any node moves: a creature whose server the last
## step took farther than the slack from where its node stood after this
## watcher's tick was moved after it, and swept there.
func look_back() -> void:
	for entry: Dictionary in _left_at.values():
		# Freed or taken out of the world since (a death, a parked world): nothing to read.
		if not is_instance_valid(entry.body) or not (entry.body as Node).is_inside_tree(): continue
		var body: CharacterBody3D = entry.body
		var server: Vector3 = (PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D).origin
		var left: Vector3 = entry.at
		if Vector2(server.x-left.x,server.z-left.z).length()>ActorContact.PLACEMENT_SLACK_M: ActorContact.note_placed_late(body)

func _physics_process(_delta: float) -> void:
	var left_at := {}
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var body := node as CharacterBody3D
		if body==null or not body.is_inside_tree(): continue
		var noted := body.has_meta(NOTED_META)
		if ActorContact.hold_body(body) and noted: ActorContact.note_placed_late(body)
		if noted: left_at[body.get_rid()] = {"at":body.global_position,"body":body}
	_left_at = left_at
