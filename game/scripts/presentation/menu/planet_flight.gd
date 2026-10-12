class_name PlanetFlight
extends Control
## The new world's planet lifting off its codex page and flying to the
## loading screen without a cut (A4.95): the same PlanetPreview node, so the
## same seed and the same rotation, moved and grown from one screen
## rectangle to another over the menus.

signal landed

## A running animation may finish, never longer than this.
const SECONDS := 1.5

var planet: PlanetPreview
var _tween: Tween

## Puts the planet on `host` (a control that covers the menus) at `from`, a
## rectangle in `host`; it is taken from wherever it sits and waits there.
static func start(host: Control, flying: PlanetPreview, from: Rect2) -> PlanetFlight:
	var flight := PlanetFlight.new()
	flight.name = "PlanetFlight"
	flight.planet = flying
	flight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(flight)
	if flying.get_parent()!=null: flying.get_parent().remove_child(flying)
	flying.position = from.position
	flying.size = from.size
	flight.add_child(flying)
	return flight

## Flies to `to` (a rectangle in the host), then emits landed.
func fly_to(to: Rect2) -> void:
	if planet==null: return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(planet,"position",to.position,SECONDS)
	_tween.tween_property(planet,"size",to.size,SECONDS)
	_tween.chain().tween_callback(func() -> void: landed.emit())

## Lets the planet go where it is (not freed) and ends the flight.
func release() -> PlanetPreview:
	if _tween!=null: _tween.kill()
	var flying := planet
	planet = null
	if flying!=null and flying.get_parent()==self: remove_child(flying)
	queue_free()
	return flying
