class_name PlayerPlacement
extends Node
## Keeps the player's physics body where the player stands after every
## placement (the user's word, 2026-10-14: "bruchsicher"). GodotPhysics3D
## takes a kinematic body's transform set after its first as the motion of its
## next step and sweeps its shapes' boxes over the whole way; a creature added
## at the world's origin and placed after took 4 to 8 ms in its next motion
## test (ActorContact.PLACEMENT_SLACK_M). The player is placed by many hands
## (the world's start, the last safe place, a cave's passage, the base,
## scripted moves), so this node runs after every other node's physics tick,
## before the server's step, and puts the physics body in place at once when
## it lies farther than the slack (ActorContact.hold_body). What the player
## does is not changed: it stands where it stood.

## After every node's physics tick but the measuring tools' (tests/frame_phases.gd).
const TICK_PRIORITY := 999999

var player: CharacterBody3D

## The watcher of `body`, a child of it (freed with it).
static func attach(body: CharacterBody3D) -> PlayerPlacement:
	var watch := PlayerPlacement.new()
	watch.name = "Placement"
	watch.player = body
	body.add_child(watch)
	return watch

func _ready() -> void:
	process_physics_priority = TICK_PRIORITY
	# A placement while the game is paused is held at the first step after it.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _physics_process(_delta: float) -> void:
	if is_instance_valid(player) and player.is_inside_tree(): ActorContact.hold_body(player)
