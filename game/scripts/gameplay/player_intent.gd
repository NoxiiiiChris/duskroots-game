class_name PlayerIntent
extends RefCounted
## What a player wants in one physics tick, as data: the held movement and
## sprint, sampled once, and the actions pressed since the tick before, in
## the order they arrived. Built once by the input reader (LocalPlayerInput)
## and never changed afterwards; the body, the session's sprint charge and
## anything else in that tick read the same object. Nothing here is saved.

## The actions that arrive as presses.
const JUMP := &"jump"
const SIT := &"sit"
## The held action that folds the rift wings into a dive (PlayerFlight).
const DIVE := &"fly_dive"

## The raw movement axes (x right, y down on the screen), up to length 1.
var move := Vector2.ZERO
## The sprint key is held.
var sprint := false
## The jump key is held (the glide, PlayerGlide).
var jump_held := false
## The dive key is held (the flight's dive, PlayerFlight).
var dive_held := false
## The presses of this tick (JUMP, SIT), oldest first.
var actions: Array[StringName] = []

func _init(move_input: Vector2 = Vector2.ZERO, sprint_held: bool = false, pressed: Array[StringName] = [], jump_down: bool = false, dive_down: bool = false) -> void:
	move = move_input
	sprint = sprint_held
	actions = pressed
	jump_held = jump_down
	dive_held = dive_down
