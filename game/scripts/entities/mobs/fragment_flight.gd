class_name FragmentFlight
extends RefCounted
## The flight of a fragment creature whose export brings a flight table
## (library.json runtime.flight; locomotion quality rule read for a flier,
## user 2026-10-08): in the air no foot stands, so the body flies on
## smoothly (FragmentMob.drive) while its wing poses change at the world's
## 100 ms beat. The creature's mind only says how it wants to fly (a mode:
## flap, glide, hover, climb, sink) and where it looks; this plays the
## mode's loop and, where a beat begins, the clip that leads on: into
## another mode (runtime.flight.changes), round an octant with a banked
## curve (the mode's left / right; a mode without them turns on the beat) or
## through a variant shown now and then. The facing changes one octant per
## beat at most and never in the middle of one.
## Pure rules on the table and the shown pose: the same runs on a host.

var mob: FragmentMob
var table: Dictionary
## The way of flying shown ("" while the creature shows its own clip).
var mode := ""
var clip := ""
var pose := 0
## A beat of the mode's loop began in the last step (its first pose shows).
var beat := false
var _pose_ms := 0.0
## What the clip shown leads to: the mode whose loop follows it and the
## octants the facing turns when it ends.
var _next_mode := ""
var _turn := 0
var _variant := ""

## Whether a creature's export flies by a flight table.
static func planned(data: Dictionary) -> bool:
	return data.get("runtime",{}).has("flight")

func _init(owner: FragmentMob) -> void:
	mob = owner
	table = mob.data.runtime.flight

## The creature shows its own clip next (an attack, a landing, a blow).
func halt() -> void:
	mode = ""
	clip = ""
	beat = false

## Asks for one of the mode's variants (runtime.flight.variants) on the next
## beat of its loop; ignored while another clip leads on.
func show_variant(name: String) -> void:
	_variant = name

## One physics step in the air: it flies in `wanted` and turns to look
## along `look` (zero: as it faces).
func fly(delta: float, wanted: String, look: Vector3 = Vector3.ZERO) -> void:
	beat = false
	if clip.is_empty() or mob.shown_clip()!=clip:
		# Out of its own clip (the takeoff, an attack): the loop's first beat.
		mode = wanted
		_pose_ms = 0.0
		_loop()
		_lead(wanted,look)
	else:
		_pose_ms += delta*1000.0
		var timing: Array = mob.data.timing_ms[clip]
		while _pose_ms>=float(timing[pose]):
			_pose_ms -= float(timing[pose])
			if pose+1<timing.size(): pose += 1
			else:
				_end()
				_lead(wanted,look)
				timing = mob.data.timing_ms[clip]
	mob.show_pose(clip,pose)

## The clip shown ended: the facing it turned to, then the loop it leads to.
func _end() -> void:
	if _turn!=0: mob.turn_to(OctantFacing.turned(mob.facing,_turn))
	if not _next_mode.is_empty(): mode = _next_mode
	_loop()

func _loop() -> void:
	_show(str(table.modes[mode].loop))
	beat = true
	_next_mode = ""
	_turn = 0

func _show(name: String) -> void:
	clip = name
	pose = 0

## Where a beat of the loop begins: the clip that leads on from here, if any.
func _lead(wanted: String, look: Vector3) -> void:
	if wanted!=mode:
		var change := str(table.changes.get(mode,{}).get(wanted,""))
		_variant = ""
		if change.is_empty():
			mode = wanted
			_loop()
		else:
			_show(change)
			_next_mode = wanted
			beat = false
			return
	var off := OctantFacing.steps(mob.facing,OctantFacing.from_world(look,mob.facing)) if not look.is_zero_approx() else 0
	if off!=0:
		var side := signi(off)
		var curve := str(table.modes[mode].get("left" if side<0 else "right",""))
		if curve.is_empty(): mob.turn_to(OctantFacing.turned(mob.facing,side))
		else:
			_show(curve)
			_turn = side
			beat = false
		return
	if not _variant.is_empty() and (table.variants.get(mode,[]) as Array).has(_variant):
		_show(_variant)
		beat = false
	_variant = ""
