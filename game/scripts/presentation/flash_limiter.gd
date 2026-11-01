class_name FlashLimiter
extends Node
## At most MAX_FLASHES bright flashes a second on screen (spells improvement
## plan, package 3; user 2026-10-21: one shared limiter now, A9's "flash off"
## uses it; visual-finish.md §16.5: at most three flashes a second, no
## full-screen flash; user 2026-10-23: flashes starting within a beat of a
## flash moment are part of it, one flash on screen, and a crackle's small arcs
## never count). A spell's bright flash (a strike's flash, a hail bolt, a
## launch flash, a blow's glow) asks `flash` first,
## or `reserve`s the moment it will show and `confirm`s it as it shows (it
## counts from the moment it really shows; Codex 2026-10-23); past the budget
## its source shows it without flashing: steady at DIMMED of
## its brightness, never on and off (FlashGate keeps a source's share). One
## per scene tree (made under its root on first use, as UltTempo is).
## Presentation only: per screen, it decides nothing of the game.

const NODE_NAME := "FlashLimiter"
const MAX_FLASHES := 3
## The sliding window the budget counts in (ms): a second, and LATE_MS on top
## (room for a flash reserved ahead to show a frame late without losing its
## place when it is confirmed).
const LATE_MS := 50
const WINDOW_MS := 1000+LATE_MS
## Flashes starting within this of a flash moment's first are part of it (ms;
## a beat of the world): one flash on screen.
const GROUP_MS := 100
## The share of its brightness a flash past the budget keeps.
const DIMMED := 0.35

## A9's "flash off" (its switch comes with A9): no flash is granted.
var off := false
## The granted flashes: id -> the moment it shows (msec; ahead while reserved).
var _shows: Dictionary = {}
var _last_id := 0

## The limiter of `node`'s tree (made under its root on first use), null
## outside a tree.
static func of(node: Node) -> FlashLimiter:
	if node==null or not node.is_inside_tree(): return null
	var root := node.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as FlashLimiter
	if found==null:
		found = FlashLimiter.new()
		found.name = NODE_NAME
		root.add_child(found)
	return found

## Whether a bright flash showing now (or at `at_ms`, the engine's clock)
## fits the budget; a granted one counts at that moment.
func flash(at_ms: int = -1) -> bool:
	return reserve(at_ms)>0

## A bright flash that will show at `at_ms` (the engine's clock; now when
## negative) reserved: its id, or 0 past the budget (never more than
## MAX_FLASHES flash moments within a window, with A9's "flash off" none). It
## counts at that
## moment until `confirm` moves it to when it really shows.
func reserve(at_ms: int = -1) -> int:
	var at := _at(at_ms)
	_forget(at)
	if off or not _fits(at,0): return 0
	_last_id += 1
	_shows[_last_id] = at
	return _last_id

## The reserved flash `id` shows now (or at `at_ms`): it counts from then on
## (never earlier than reserved). False, and it no longer counts, when the
## budget has no room for it then (its source shows it steady instead).
func confirm(id: int, at_ms: int = -1) -> bool:
	if not _shows.has(id): return false
	var at := maxi(_at(at_ms),int(_shows[id]))
	_forget(at)
	if off or not _fits(at,id):
		_shows.erase(id)
		return false
	_shows[id] = at
	return true

## A reserved flash that will not show gives its place back.
func cancel(id: int) -> void:
	_shows.erase(id)

## `at_ms`, or the engine's clock when negative.
func _at(at_ms: int) -> int:
	return Time.get_ticks_msec() if at_ms<0 else at_ms

## Flashes too old to share a window with anything still to come go.
func _forget(at: int) -> void:
	var horizon := mini(at,Time.get_ticks_msec())-WINDOW_MS
	for id: int in _shows.keys():
		if int(_shows[id])<=horizon: _shows.erase(id)

## Whether a flash at `at` fits beside the others (`skip`: its own id, moved):
## the flashes make moments (each its first flash and those within GROUP_MS
## of it), and no window holds more than MAX_FLASHES of them.
func _fits(at: int, skip: int) -> bool:
	var times: Array[int] = [at]
	for id: int in _shows:
		if id!=skip: times.append(int(_shows[id]))
	times.sort()
	var moments: Array[int] = []
	for time: int in times:
		if moments.is_empty() or time-moments[moments.size()-1]>=GROUP_MS: moments.append(time)
	for index in range(moments.size()-MAX_FLASHES):
		if moments[index+MAX_FLASHES]-moments[index]<WINDOW_MS: return false
	return true

## The brightness a flash of `bright` shows at `now_ms`: whole when it is
## granted (`flash`), DIMMED of it past the budget.
func brightness(bright: float, now_ms: int = -1) -> float:
	return bright if flash(now_ms) else bright*DIMMED
