class_name FlashGate
extends RefCounted
## One source's share of the shared flash budget (spells improvement plan,
## package 3; user 2026-10-21: at most three bright flashes a second; Codex
## 2026-10-23): every flash of the source reserves the moment it will show
## with the FlashLimiter (a flash that follows a dark beat before that dark
## beat) and confirms it as it really shows, so past the budget the source
## stays steady (dimmed, its dark beats filled) and never goes on and off.
## Presentation only.

## Milliseconds a second (the limiter's clock).
const MSEC := 1000.0

## Whether the source stays steady past the budget.
var steady := false
## The coming flash's reservation (NONE: none; FREE outside a tree).
const NONE := -1
const FREE := 0
var _reservation := NONE

## The intensity the source shows with: whole, FlashLimiter.DIMMED when steady.
func dim() -> float:
	return FlashLimiter.DIMMED if steady else 1.0

## Whether a flash is reserved and not shown yet.
func granted() -> bool:
	return _reservation!=NONE

## The coming flash, showing `in_s` from now, reserved ahead (before the dark
## beat it follows, or as a strike's leader starts to grow) in `node`'s tree:
## past the budget the source stays steady from now on.
func ask_ahead(node: Node, in_s: float) -> void:
	drop(node)
	_reservation = _reserve(node,in_s)
	if _reservation==NONE: steady = true

## A flash starts on the coming beat, showing `in_s` from now: reserved ahead,
## else reserved now in `node`'s tree; past the budget the source stays
## steady.
func ask_start(node: Node, in_s: float) -> void:
	if steady or _reservation!=NONE: return
	_reservation = _reserve(node,in_s)
	if _reservation==NONE: steady = true

## The flash starts showing now: its reservation confirmed for this moment;
## past the budget by then (a hitch, a pause), the source stays steady from
## this beat on.
func shows(node: Node) -> void:
	if steady or _reservation==NONE: return
	var limiter := FlashLimiter.of(node)
	if _reservation!=FREE and limiter!=null and not limiter.confirm(_reservation): steady = true
	_reservation = NONE

## A reserved flash that will not show (its source goes) gives its place back.
func drop(node: Node) -> void:
	var limiter := FlashLimiter.of(node)
	if _reservation>FREE and limiter!=null: limiter.cancel(_reservation)
	_reservation = NONE

## `strobe`'s brightness on `beat`; steady, a dark beat takes the brightness of
## the beat before it.
func strobe_at(strobe: Array[float], beat: int) -> float:
	for index in range(beat,-1,-1):
		if strobe[index]>0.0 or not steady: return strobe[index]
	return 0.0

## The beat of `strobe` after `beat` that flashes again (-1: none).
static func next_flash(strobe: Array[float], beat: int) -> int:
	for index in range(beat+1,strobe.size()):
		if strobe[index]>0.0: return index
	return -1

## A flash showing `in_s` from now reserved with the FlashLimiter of
## `node`'s tree: its id, FREE outside a tree, NONE past the budget.
static func _reserve(node: Node, in_s: float) -> int:
	var limiter := FlashLimiter.of(node)
	if limiter==null: return FREE
	var id := limiter.reserve(Time.get_ticks_msec()+roundi(maxf(in_s,0.0)*MSEC))
	return id if id>0 else NONE
