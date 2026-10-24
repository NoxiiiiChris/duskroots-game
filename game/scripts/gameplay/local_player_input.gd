class_name LocalPlayerInput
extends Node
## The only reader of movement input on this machine. A child of the body it
## feeds, so it pauses and goes with it; a body without one (a remote
## player's) stands on its neutral intent.
##
## The tick contract:
##   1. Presses (jump, sit) are queued when the app hands them in (`press`),
##      in their order; nothing is dropped or merged, as two presses between
##      two ticks were two calls before.
##   2. At the start of a physics tick, before every other node, the held
##      movement, the sprint and the held jump key are sampled once into one
##      PlayerIntent together with the queued presses.
##   3. The body takes that intent (`receive_intent`): the presses act at
##      once, in their order, then the session's sprint charge and the
##      body's own tick read the same intent.
##   4. The presses are used up with that tick, whether or not the body
##      accepted them (a refused jump was lost before as well).
##   5. What reaches `press` is still decided by the app's input handling:
##      the rift tool and the menus come first, unchanged.
## Scripted moves that run per drawn frame (bed, seat, ladder:
## BaseController) read the held movement and the jump key's press through
## `move` and `jump_just_pressed` at their own moment, as they did.

const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const MOVE_UP := &"move_up"
const MOVE_DOWN := &"move_down"
const SPRINT := &"sprint"
## Before every other node's physics tick.
const TICK_PRIORITY := -1000

var _pressed: Array[StringName] = []

func _init() -> void:
	name = "LocalInput"
	process_physics_priority = TICK_PRIORITY

## Gives `body` (a player) this machine's input.
static func attach(body: CharacterBody3D) -> LocalPlayerInput:
	var reader := LocalPlayerInput.new()
	body.add_child(reader)
	return reader

## A press that arrived as an event (PlayerIntent.JUMP, PlayerIntent.SIT).
func press(action: StringName) -> void:
	_pressed.append(action)

## The held movement right now.
func move() -> Vector2:
	return Input.get_vector(MOVE_LEFT,MOVE_RIGHT,MOVE_UP,MOVE_DOWN)

## The jump key went down in this frame.
func jump_just_pressed() -> bool:
	return Input.is_action_just_pressed(PlayerIntent.JUMP)

func _physics_process(_delta: float) -> void:
	var intent := PlayerIntent.new(move(),Input.is_action_pressed(SPRINT),_pressed,Input.is_action_pressed(PlayerIntent.JUMP))
	_pressed = []
	get_parent().call(&"receive_intent",intent)
