class_name FragmentFlight
extends BeatLoops
## The flight of a fragment creature whose export brings a flight table
## (library.json runtime.flight; locomotion quality rule read for a flier,
## user 2026-10-08): in the air no foot stands, so the body flies on
## smoothly (FragmentMob.drive) while its wing poses change at the world's
## 100 ms beat (BeatLoops, the beat a fish swims by too). The creature's mind
## only says how it wants to fly (a mode: flap, glide, hover, climb, sink)
## and where it looks; the flight table's changes lead from mode to mode, its
## banked curves round an octant, its variants show now and then.
## Pure rules on the table and the shown pose: the same runs on a host.

var mob: FragmentMob

## Whether a creature's export flies by a flight table.
static func planned(data: Dictionary) -> bool:
	return data.get("runtime",{}).has("flight")

func _init(owner: FragmentMob) -> void:
	super(owner,owner.data.runtime.flight,owner.data.timing_ms)
	mob = owner

## One physics step in the air: it flies in `wanted` and turns to look
## along `look` (zero: as it faces).
func fly(delta: float, wanted: String, look: Vector3 = Vector3.ZERO) -> void:
	play(delta,wanted,look)
