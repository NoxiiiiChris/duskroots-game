class_name MenuMarker
extends Control
## The selection marker of the floating menus (user 2026-10-25, "Runenstein"):
## a small rune stone that floats before the lit MenuEntry. There is one per
## menu root (the outermost Control above the entries), made by the first
## entry that takes the focus. On a focus change it glides in whole texels to
## the new entry; a new screen (the old entry gone) places it at once. Its
## rune then breathes on the world's beat and the stone lifts one texel in
## the bright half. It hides while no entry of its root is lit. Drawn in code
## on the HUD grid; the rune is its own child, so a breath only changes that
## child's alpha and never redraws the stone.

const NODE_NAME := &"MenuMarker"
const TEXEL := MenuStyle.TEXEL
## The stone in texels: o outline, l lit rim, s slate, c the rune, g the
## rune's light on the ground below it.
const PATTERN := [
	"...oooo...",
	"..ollllo..",
	".ollsssso.",
	"olssscssso",
	"osssccssso",
	"osssscssso",
	"ossscscsso",
	"osssscssso",
	"osssccssso",
	".osssscso.",
	"..osssso..",
	"...oooo...",
	"..........",
	"...gggg...",
]
const COLUMNS := 10
## Rows of the stone itself (without its light); they centre on the text.
const STONE_ROWS := 12
const STONE_LIT := Color("524a78")
const STONE := Color("2e284a")
const GROUND_ALPHA := 0.35
## Canvas units between the stone and the entry's text.
const GAP := 6
## How far the marker reaches before an entry's text (canvas units).
const REACH := GAP+COLUMNS*TEXEL
const GLIDE_SECONDS := 0.12
const BREATH_SECONDS := 4.0
const BREATH_LOW := 0.45
const BREATH_HIGH := 1.0
## Above this share of the breath the stone floats one texel higher.
const LIFT_SHARE := 0.5

var _target: MenuEntry
var _rune: Control
var _glide: Tween
var _from := Vector2.ZERO
var _clock := 0.0
var _lift := 0.0

func _init() -> void:
	name = NODE_NAME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(COLUMNS,PATTERN.size())*TEXEL
	visible = false
	_rune = Control.new()
	_rune.name = "Rune"
	_rune.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rune.draw.connect(_draw_rune)
	add_child(_rune)
	set_process(false)

## The marker of `entry`'s menu root follows it (made there on first use).
static func follow(entry: MenuEntry) -> void:
	var host := host_of(entry)
	if host==null: return
	var marker := host.get_node_or_null(String(NODE_NAME)) as MenuMarker
	if marker==null:
		marker = MenuMarker.new()
		host.add_child(marker)
	marker.track(entry)

## The outermost Control above `node`, or null.
static func host_of(node: Node) -> Control:
	var host: Control = null
	var above := node.get_parent()
	while above is Control:
		host = above
		above = above.get_parent()
	return host

## The entry the marker stands before, or null.
func target() -> MenuEntry:
	return _target if _present(_target) else null

func gliding() -> bool:
	return _glide!=null and _glide.is_running()

## Glides to `entry` from the one it stood before, or stands there at once
## when there was none on screen.
func track(entry: MenuEntry) -> void:
	if not entry.lit():
		return
	var glide := visible and _present(_target) and _target!=entry
	_target = entry
	_rune.queue_redraw()
	if _glide!=null: _glide.kill()
	_glide = null
	if glide:
		_from = position
		_glide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_glide.tween_method(_glide_step,0.0,1.0,GLIDE_SECONDS)
	else:
		position = home(entry)+Vector2(0,_lift)
	visible = true
	set_process(true)

## Where the marker stands before `entry`, in its root's coordinates on the
## texel grid: GAP before the text, the stone centred on the text's height.
func home(entry: MenuEntry) -> Vector2:
	var local := Vector2(entry.text_left()-GAP-size.x,(entry.size.y-STONE_ROWS*TEXEL)*0.5)
	var at := (get_parent() as CanvasItem).get_global_transform().affine_inverse()*(entry.get_global_transform()*local)
	return at.snapped(Vector2(TEXEL,TEXEL))

func _glide_step(share: float) -> void:
	if _present(_target): position = _from.lerp(home(_target),share).snapped(Vector2(TEXEL,TEXEL))+Vector2(0,_lift)

func _process(delta: float) -> void:
	if not _present(_target) or not _target.lit():
		_target = null
		visible = false
		set_process(false)
		return
	advance(delta)
	if not gliding(): position = home(_target)+Vector2(0,_lift)

## Steps the breath on the beat (tests call it directly).
func advance(seconds: float) -> void:
	var before := MedallionOrbit.beats_in(_clock)
	_clock += seconds
	if MedallionOrbit.beats_in(_clock)==before: return
	var share := breath()
	_rune.modulate.a = lerpf(BREATH_LOW,BREATH_HIGH,share)
	_lift = -float(TEXEL) if share>LIFT_SHARE else 0.0

## The breath at the current beat, 0..1: a slow sine.
func breath() -> float:
	var time := MedallionOrbit.beats_in(_clock)*MedallionOrbit.BEAT_SECONDS
	return 0.5-0.5*cos(time*TAU/BREATH_SECONDS)

## Whether `entry` is still on screen. Untyped: the entry may already be
## freed (a fade clears a screen after this frame's _process), and a freed
## instance must not reach a typed parameter.
static func _present(entry: Variant) -> bool:
	if not is_instance_valid(entry): return false
	var shown := entry as MenuEntry
	return shown!=null and shown.is_inside_tree() and not shown.is_queued_for_deletion() and shown.is_visible_in_tree()

func _draw() -> void:
	var colours := {"o":MenuStyle.ENGRAVE,"l":STONE_LIT,"s":STONE,"c":STONE}
	_paint(self,colours)

func _draw_rune() -> void:
	var rift := _target.rift_colour if _present(_target) else MenuStyle.RIFT
	_paint(_rune,{"c":rift,"g":Color(rift,GROUND_ALPHA)})

static func _paint(canvas: CanvasItem, colours: Dictionary) -> void:
	for row in PATTERN.size():
		var line: String = PATTERN[row]
		for column in line.length():
			var key := line[column]
			if colours.has(key): canvas.draw_rect(Rect2(column*TEXEL,row*TEXEL,TEXEL,TEXEL),colours[key])
