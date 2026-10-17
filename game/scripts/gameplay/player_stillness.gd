class_name PlayerStillness
extends RefCounted
## Why a player's body holds still: two independent sets of named reasons.
##   * input blocked: the body takes no movement, sprint, jump, sit or
##     strike, but gravity, status effects and its animation run on;
##   * physics held: the body's whole physics tick rests.
## Each owner adds and takes back its own reason; the body is free again
## only when no reason is left, so overlapping owners (a panel under the
## pause menu, a death on a ladder) never free it for each other.
##
## Reason            blocks input  holds physics  owner, from .. to
## NOT_STARTED       yes           -              a new body .. play starts (App.resume)
## LOADING           -             yes            App.open_world .. the spawn ground is verified
## MENU              yes           -              App.show_menu .. App.resume
## PANEL             yes           -              ArtefactPanel.open_at .. close
## RIFTWEAVE         yes           -              RiftweaveScreen.open .. close
## TRAVEL            yes           yes            WorldSpaces: between two spaces; the physics
##                                                from the arrival, the input once the other
##                                                side has opened
## RESPAWN           -             yes            BaseController.defeated .. the ground there
##                                                collides
## SCRIPTED          -             yes            PlayerScriptedMoves.begin .. end (bed,
##                                                seat, ladder; action_locked holds the input)
## STAGE             yes           -              stage scripts (captures) through
##                                                Player.controls_enabled
## A reset of the body (Player.reset_local_animation_state) ends a scripted
## move and takes SCRIPTED back; no other reason is touched by a reset or a
## teleport: their owners release them. The single-player pause stops the
## node as a whole (process_mode) and is no reason here.

const NOT_STARTED := &"not_started"
const LOADING := &"loading"
const MENU := &"menu"
const PANEL := &"panel"
const RIFTWEAVE := &"riftweave"
const TRAVEL := &"travel"
const RESPAWN := &"respawn"
const SCRIPTED := &"scripted"
const STAGE := &"stage"

var _body: CharacterBody3D
var _input: Array[StringName] = [NOT_STARTED]
var _physics: Array[StringName] = []

func _init(body: CharacterBody3D) -> void:
	_body = body

func input_blocked() -> bool:
	return not _input.is_empty()

func physics_held() -> bool:
	return not _physics.is_empty()

## The reasons that hold right now (checks, diagnostics).
func input_reasons() -> Array[StringName]:
	return _input.duplicate()

func physics_reasons() -> Array[StringName]:
	return _physics.duplicate()

func block_input(reason: StringName) -> void:
	if not reason in _input: _input.append(reason)

func unblock_input(reason: StringName) -> void:
	_input.erase(reason)

## Takes every input reason back at once (a stage script frees its figure).
func free_input() -> void:
	_input.clear()

func hold_physics(reason: StringName) -> void:
	if not reason in _physics: _physics.append(reason)
	_body.set_physics_process(false)

func release_physics(reason: StringName) -> void:
	_physics.erase(reason)
	if _physics.is_empty(): _body.set_physics_process(true)
