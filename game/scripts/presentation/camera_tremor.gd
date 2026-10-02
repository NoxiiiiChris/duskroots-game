class_name CameraTremor
extends Node
## The ground shakes under a heavy footfall or impact (user 2026-10-01: the
## world answers a colossus' steps): a short vertical kick of the view in
## whole screen pixels, fading with the distance from the screen's focus and
## dying away in steps. Presentation only, on the local camera.

## A kick of weight 1 at the focus moves the view this far (m); the heaviest
## kick moves it MAX_M.
const METRES_PER_WEIGHT := 0.012
const MAX_M := 0.12
## Beyond this distance from the focus (m) nothing is felt.
const REACH_M := 26.0
## The shake swings at this rate (1/s) and dies away over this time (s).
const RATE := 18.0
const SECONDS := 0.32

var camera: Camera3D
var focus := Callable()
## Off for players who do not want the view to move (accessibility).
var enabled := true
var _amount := 0.0
var _age := 0.0

func configure(view: Camera3D, focus_point: Callable) -> void:
	camera = view
	focus = focus_point
	name = "CameraTremor"

## A blow of `weight` (Footfalls weights) hits the ground at `at`.
func kick(at: Vector3, weight: float) -> void:
	if not enabled or not focus.is_valid(): return
	var centre: Vector3 = focus.call()
	var near := 1.0-clampf(Vector2(at.x-centre.x,at.z-centre.z).length()/REACH_M,0.0,1.0)
	var amount := minf(weight*METRES_PER_WEIGHT,MAX_M)*near
	if amount<=_amount*_fade(): return
	_amount = amount
	_age = 0.0

func _fade() -> float:
	return maxf(0.0,1.0-_age/SECONDS)

func _process(delta: float) -> void:
	if camera==null: return
	if _amount<=0.0:
		return
	_age += delta
	var texel := camera.size/float(maxi(1,camera.get_viewport().get_visible_rect().size.y))
	var offset := -cos(_age*RATE)*_amount*_fade()
	# Whole screen pixels: the pixel grid never shimmers.
	camera.v_offset = roundf(offset/texel)*texel
	if _age>=SECONDS:
		_amount = 0.0
		camera.v_offset = 0.0
