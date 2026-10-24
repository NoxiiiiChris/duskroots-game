class_name EffectLights
extends Node
## One budget for the lights of every creature's effects (user 2026-10-16,
## after the flame elemental's count run: a terrain mesh was reached by more
## than the engine's 8 omni lights an object in half the frames, up to 23,
## and the engine kept the first 8 in its own pairing order). An effect says
## how bright its light wants to be (`want`); once a frame the budget shows
## the MAX_LIGHTS newest of them and keeps the rest dark (their pixels still
## glow in their own colour). A light the views hide (CutawayPieces: no render
## layer) lights nothing and gives its place up (user 2026-10-23).
## Presentation only: no simulation reads it.

const MAX_LIGHTS := 6
const NODE_NAME := "EffectLights"
## It decides after every effect told it what it wants this frame.
const PRIORITY := 1000

## instance id -> {"light": WeakRef, "energy": float, "order": int}
static var _wishes := {}
static var _order := 0
static var _budget: EffectLights

## `light` wants `energy` (0: dark). It shows on the budget's next decision
## if it is among the newest; until then it keeps what it had.
static func want(light: OmniLight3D, energy: float) -> void:
	var id := light.get_instance_id()
	if energy<=0.0:
		_wishes.erase(id)
		light.visible = false
		return
	light.light_energy = energy
	if _wishes.has(id): _wishes[id].energy = energy
	else:
		_order += 1
		_wishes[id] = {"light":weakref(light),"energy":energy,"order":_order}
	if not is_instance_valid(_budget) and light.is_inside_tree():
		_budget = EffectLights.new()
		_budget.name = NODE_NAME
		_budget.process_priority = PRIORITY
		light.get_tree().root.add_child.call_deferred(_budget)

## How many effect lights show now (tests).
static func shown() -> int:
	var count := 0
	for wish: Dictionary in _wishes.values():
		var light := (wish.light as WeakRef).get_ref() as OmniLight3D
		if light!=null and light.visible: count += 1
	return count

func _process(_delta: float) -> void:
	for id: int in _wishes.keys():
		if (_wishes[id].light as WeakRef).get_ref()==null: _wishes.erase(id)
	var ids: Array = _wishes.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return int(_wishes[a].order)>int(_wishes[b].order))
	var shown_now := 0
	for id: int in ids:
		var light := (_wishes[id].light as WeakRef).get_ref() as OmniLight3D
		light.visible = light.layers!=0 and shown_now<MAX_LIGHTS
		if light.visible: shown_now += 1

func _exit_tree() -> void:
	if _budget==self: _budget = null
