class_name BeatLoops
extends RefCounted
## A creature's loops played at the world's 100 ms beat, for a body no foot
## carries (locomotion quality rule read for a flier in the air, user
## 2026-10-08, and for a fish in the water, 2026-10-25): its body moves on
## smoothly while its poses change on the beat. The creature's mind only says
## how it wants to move (a mode) and where it looks; this plays the mode's
## loop and, where a beat begins, the clip that leads on: into another mode
## (`changes`), round an octant with a curve (the mode's left / right; a mode
## without them turns on the beat) or through a variant shown now and then.
## The facing changes one octant per beat at most and never in the middle of
## one. Its table: {modes: {mode: {loop, left?, right?}}, changes: {mode:
## {mode: clip}}, variants: {mode: [clip]}}; the clips' poses are timed by
## the creature's library (timing_ms).
## Pure rules on the table and the shown pose: the same runs on a host.

## The creature it plays on (a Creature, or a FishBody): it answers beat_clip,
## show_pose, turn_to and facing, the four things played here.
var body: Object
var table: Dictionary
var timing: Dictionary
## The way of moving shown ("" while the creature shows its own clip).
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

func _init(by: Object, loops: Dictionary, timing_ms: Dictionary) -> void:
	body = by
	table = loops
	timing = timing_ms

## The creature shows its own clip next (an attack, a landing, a blow).
func halt() -> void:
	mode = ""
	clip = ""
	beat = false

## Asks for one of the mode's variants (table variants) on the next beat of
## its loop; ignored while another clip leads on.
func show_variant(name: String) -> void:
	_variant = name

## One physics step: it moves in `wanted` and turns to look along `look`
## (zero: as it faces).
func play(delta: float, wanted: String, look: Vector3 = Vector3.ZERO) -> void:
	beat = false
	if clip.is_empty() or body.beat_clip()!=clip:
		# Out of its own clip (the takeoff, an attack): the loop's first beat.
		mode = wanted
		_pose_ms = 0.0
		_loop()
		_lead(wanted,look)
	else:
		_pose_ms += delta*1000.0
		var poses: Array = timing[clip]
		while _pose_ms>=float(poses[pose]):
			_pose_ms -= float(poses[pose])
			if pose+1<poses.size(): pose += 1
			else:
				_end()
				_lead(wanted,look)
				poses = timing[clip]
	body.show_pose(clip,pose)

## The clip shown ended: the facing it turned to, then the loop it leads to.
func _end() -> void:
	if _turn!=0: body.turn_to(OctantFacing.turned(body.facing,_turn))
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
		var change := str(table.get("changes",{}).get(mode,{}).get(wanted,""))
		_variant = ""
		if change.is_empty():
			mode = wanted
			_loop()
		else:
			_show(change)
			_next_mode = wanted
			beat = false
			return
	var off := OctantFacing.steps(body.facing,OctantFacing.from_world(look,body.facing)) if not look.is_zero_approx() else 0
	if off!=0:
		var side := signi(off)
		var curve := str(table.modes[mode].get("left" if side<0 else "right",""))
		if curve.is_empty(): body.turn_to(OctantFacing.turned(body.facing,side))
		else:
			_show(curve)
			_turn = side
			beat = false
		return
	if not _variant.is_empty() and (table.get("variants",{}).get(mode,[]) as Array).has(_variant):
		_show(_variant)
		beat = false
	_variant = ""
