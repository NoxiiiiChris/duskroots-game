class_name UltFraming
extends Node
## The world camera frames an ult's moment (ults, Documentation/plan/ults.md;
## user 2026-10-20: the whole spell stays in the picture, "Kleiner + Kamera
## folgt"): while it lasts the camera keeps its caster, its figure, its target
## and its impact in the picture between the cinema bands. It shifts first,
## only as far as something would leave the picture, and draws back only when
## all of it no longer fits at the player's zoom; it glides there and back in
## real time (an ult's slow motion does not slow it); at its impact it
## punches in (`punch`: the picture a share smaller for a blink, gliding back
## over PUNCH_OUT_S; the A9 switch "screen shake off" is to quiet it with the
## tremor). What reaches into the sky
## on purpose (the pillar, the sky's bolts) is not framed. This device's
## camera only: only the caster's view follows.
##
## By owner (a cast's id): `open` hands it a provider of the world points to
## keep in the picture, asked every frame; `close` lets the camera glide back;
## another owner's close leaves it be. A provider that goes or gives nothing,
## or a moment past MAX_OPEN_S, closes it by itself. The app's camera asks
## `active()` every frame and takes `size` and `shift` from `frame()`, the way
## it takes the Rissgeflecht's framing (RiftweaveFraming).

const NODE_NAME := "UltFraming"
## How far a point keeps from the picture's edge (m), how fast the camera
## glides (1/s, real time), how far it draws back at most (picture height, m),
## how long a moment holds it at most (real s), how close it counts as back.
const MARGIN_M := 1.0
const GLIDE_RATE := 5.0
const MAX_SIZE := 40.0
const MAX_OPEN_S := 10.0
const BACK_M := 0.02
## The longest step one frame glides by (real s: a hitch does not jump it).
const MAX_STEP_S := 0.1
## A punch comes in over PUNCH_IN_S and goes over PUNCH_OUT_S (real s).
const PUNCH_IN_S := 0.05
const PUNCH_OUT_S := 0.35

## The camera's picture height (its punch in it) and its shift on the screen's plane now.
var size := 0.0
var shift := Vector3.ZERO
var _glided := 0.0
var _punch := 0.0
var _punch_ms := 0
var _owner := -1
var _points := Callable()
var _until_ms := 0
var _last_ms := 0
var _open := false

## The framing of `node`'s tree (made under its root when `make`).
static func of(node: Node, make: bool = true) -> UltFraming:
	if node==null or not node.is_inside_tree(): return null
	var root := node.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as UltFraming
	if found==null and make:
		found = UltFraming.new()
		found.name = NODE_NAME
		root.add_child(found)
	return found

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## `owner`'s moment keeps the world points `points` returns in the picture.
func open(owner: int, points: Callable) -> void:
	_owner = owner
	_points = points
	_open = true
	_until_ms = Time.get_ticks_msec()+int(MAX_OPEN_S*1000.0)

## `owner`'s moment is over: the camera glides back (another owner's stays).
func close(owner: int) -> void:
	if owner==_owner: _open = false

## Whether it still frames or glides back (the app keeps asking).
func active() -> bool:
	return _open or _glided>0.0

## `owner`'s moment struck home: the picture punches in by `share` (0..1).
func punch(owner: int, share: float) -> void:
	if owner!=_owner or not _open or share<=0.0: return
	_punch = clampf(share,0.0,1.0)
	_punch_ms = Time.get_ticks_msec()

## How far the punch has the picture in now (share), `now` ms.
func punched(now: int) -> float:
	if _punch<=0.0: return 0.0
	var since := float(now-_punch_ms)/1000.0
	if since<PUNCH_IN_S: return _punch*since/PUNCH_IN_S
	return _punch*(1.0-clampf((since-PUNCH_IN_S)/PUNCH_OUT_S,0.0,1.0))

## One frame of the camera at the player's zoom `zoom` (picture height, m),
## its axes `right` and `up`, looking at `focus`, a picture `aspect` wide per
## unit of height: `size` and `shift` glide toward what keeps the points in it.
func frame(zoom: float, right: Vector3, up: Vector3, focus: Vector3, aspect: float) -> void:
	var now := Time.get_ticks_msec()
	var step := clampf(float(now-_last_ms)/1000.0,0.0,MAX_STEP_S) if _last_ms>0 else 0.0
	_last_ms = now
	if _glided<=0.0: _glided = zoom
	var goal_size := zoom
	var goal_shift := Vector3.ZERO
	if _open and now>=_until_ms: _open = false
	if _open:
		var points: Variant = _points.call() if _points.is_valid() else PackedVector3Array()
		if not points is PackedVector3Array or (points as PackedVector3Array).is_empty():
			_open = false
		else:
			var visible := 1.0-UltCinema.covered(self)
			var goal := keep(points,zoom,right,up,focus,aspect,visible)
			goal_size = goal[0]
			goal_shift = goal[1]
	var glide := 1.0-exp(-GLIDE_RATE*step)
	_glided = lerpf(_glided,goal_size,glide)
	shift = shift.lerp(goal_shift,glide)
	var punch_now := punched(now)
	if _punch>0.0 and float(now-_punch_ms)/1000.0>=PUNCH_IN_S+PUNCH_OUT_S: _punch = 0.0
	size = _glided*(1.0-punch_now)
	if not _open and _punch<=0.0 and absf(_glided-zoom)<BACK_M and shift.length()<BACK_M:
		_glided = 0.0
		size = 0.0
		shift = Vector3.ZERO
		_last_ms = 0

## The picture's height and the shift that keep `points` (world) in an
## orthogonal camera's picture with axes `right` and `up` looking at `focus`:
## at the player's `zoom` shifted only as far as a point would leave it, else
## drawn back until they all fit, centred; `visible` is the share of the
## picture's height between the cinema bands, `aspect` its width per height.
static func keep(points: PackedVector3Array, zoom: float, right: Vector3, up: Vector3, focus: Vector3, aspect: float, visible: float) -> Array:
	var low := Vector2.INF
	var high := -Vector2.INF
	for point: Vector3 in points:
		var on := Vector2((point-focus).dot(right),(point-focus).dot(up))
		low = low.min(on)
		high = high.max(on)
	var spread := high-low+Vector2.ONE*MARGIN_M*2.0
	var view := clampf(maxf(zoom,maxf(spread.y/maxf(visible,0.01),spread.x/maxf(aspect,0.01))),zoom,maxf(zoom,MAX_SIZE))
	var half := Vector2(view*aspect,view*visible)*0.5-Vector2.ONE*MARGIN_M
	var move := Vector2(_into(low.x,high.x,half.x),_into(low.y,high.y,half.y))
	return [view,right*move.x+up*move.y]

## How far to move a view of half width `half` so that `low`..`high` (round
## its middle) lie inside it: nothing when they do, as little as it takes
## when one side sticks out, their middle when they are wider than it.
static func _into(low: float, high: float, half: float) -> float:
	if high-low>=half*2.0: return (low+high)*0.5
	if high>half: return high-half
	if low<-half: return low+half
	return 0.0
