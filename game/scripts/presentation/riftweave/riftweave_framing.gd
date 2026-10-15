class_name RiftweaveFraming
extends RefCounted
## How the world camera frames the figure while the Rissgeflecht is open (user
## 2026-10-15): the camera keeps following the player and gets a shift on the
## screen's plane, so the figure's feet stand where the page needs them (above
## the core on the first screen, at the strip's left on the detail page), and a
## fixed zoom, the mockups' one. Both come in steps at the world's beat on
## opening and go back the same way on closing. Pure arithmetic: the app asks
## for the shift and the size every frame; nothing here draws.

## The world's beat.
const BEAT := PlayerStride.BEAT_S
const STEPS := 3
## The layout's size and middle in canvas units (project viewport size).
const LAYOUT := Vector2(1440.0,900.0)

## The mockups' zoom: the world camera's default size, set by its owner
## (App.CAMERA_DEFAULT_SIZE), so a retuned default carries over.
var fixed_size := 0.0
## 0 closed .. 1 fully framed, in steps of 1/STEPS.
var share := 0.0
var opening := false
## Where the feet stand on the page, in canvas units.
var target := LAYOUT*0.5
var _time := 0.0

func open() -> void:
	opening = true

func close() -> void:
	opening = false

## True while the framing still moves or holds (the app keeps asking).
func active() -> bool:
	return opening or share>0.0

## Advances the steps; returns true when the share changed.
func advance(delta: float) -> bool:
	if not active(): return false
	var goal := 1.0 if opening else 0.0
	if is_equal_approx(share,goal):
		_time = 0.0
		return false
	_time += delta
	if _time<BEAT: return false
	_time -= BEAT
	share = clampf(share+(1.0 if opening else -1.0)/float(STEPS),0.0,1.0)
	if is_equal_approx(share,goal): share = goal   # thirds never sum to exactly 0 or 1
	return true

## The camera size: the player's zoom stepped toward the fixed one.
func size(player_size: float) -> float:
	return lerpf(player_size,fixed_size if fixed_size>0.0 else player_size,share)

## The shift added to the camera's focus so the feet at world point `feet` meet
## `target` on the page. `right` and `up` are the camera's axes, `per_unit` the
## world metres per canvas unit (an orthogonal camera: its size over the
## layout's height), `focus` where the camera looks without the shift.
static func full_shift(right: Vector3, up: Vector3, per_unit: float, feet: Vector3, focus: Vector3, goal: Vector2) -> Vector3:
	var away := feet-focus
	var now := LAYOUT*0.5+Vector2(away.dot(right),-away.dot(up))/per_unit
	return right*(now.x-goal.x)*per_unit+up*(goal.y-now.y)*per_unit

func shift(right: Vector3, up: Vector3, camera_size: float, feet: Vector3, focus: Vector3) -> Vector3:
	if share<=0.0: return Vector3.ZERO
	return full_shift(right,up,camera_size/LAYOUT.y,feet,focus,target)*share
