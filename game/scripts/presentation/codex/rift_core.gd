class_name RiftCore
extends Control
## The core of the Rissgeflecht as a small ink drawing (A4.95; the energy
## tree of A6 grows from the same core): a dark rift blot with a bronze rim,
## a dotted inner circle, the core ring in the element's colour round a dark
## heart with the element's symbol, and four short rift veins. Code-drawn on whole pixels.

const SIDE := 52
const CENTRE := 26.0
## The blot's edge wobbles round its radius: two sines of the angle.
const BLOT_RADIUS := 21.0
const BLOT_WAVES := [Vector3(2.2,5.0,1.0),Vector3(1.4,9.0,0.0)]
const BLOT_COLOUR := Color("13172b")
const RIM_COLOUR := Color("8a5a2e")
const DOT_RADIUS := 14.0
const DOT_STEP := 0.14
const DOT_COLOUR := Color("2a3150")
const RING_INNER := 7.0
const RING_OUTER := 9.5
## Out to this radius the ring shows the full colour, beyond it the shade.
const RING_LIT := 8.2
const RING_SHADE := 0.6
const HEART_COLOUR := Color("0c0f1f")
const VEIN_COLOUR := Color("4fd8c8")
const VEIN_ANGLES := [0.6,2.3,3.9,5.3]
const VEIN_START := 22.0
const VEIN_STEPS := 4
const VEIN_WOBBLE := 0.8
const VEIN_SEED := 5

## The element's colour (ElementMatrix palette).
var colour := Color.WHITE: set = set_colour
## The element's small symbol in the heart (ElementSymbols), or none.
var symbol: Texture2D: set = set_symbol

func _init() -> void:
	custom_minimum_size = Vector2(SIDE,SIDE)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_colour(value: Color) -> void:
	colour = value
	queue_redraw()

func set_symbol(value: Texture2D) -> void:
	symbol = value
	queue_redraw()

func _draw() -> void:
	for y in range(SIDE):
		for x in range(SIDE):
			var offset := Vector2(x+0.5-CENTRE,y+0.5-CENTRE)
			var distance := offset.length()
			var angle := offset.angle()
			var edge := BLOT_RADIUS
			for wave: Vector3 in BLOT_WAVES: edge += wave.x*sin(angle*wave.y+wave.z)
			var shade := Color(0,0,0,0)
			if distance<RING_INNER: shade = HEART_COLOUR
			elif distance<RING_OUTER: shade = colour if distance<RING_LIT else Color(colour.r*RING_SHADE,colour.g*RING_SHADE,colour.b*RING_SHADE)
			elif distance<edge-1.0: shade = BLOT_COLOUR
			elif distance<edge: shade = RIM_COLOUR
			if shade.a>0.0: draw_rect(Rect2(x,y,1,1),shade)
	var turn := 0.0
	while turn<TAU:
		draw_rect(Rect2(floorf(CENTRE+cos(turn)*DOT_RADIUS),floorf(CENTRE+sin(turn)*DOT_RADIUS),1,1),DOT_COLOUR)
		turn += DOT_STEP
	var rng := RandomNumberGenerator.new()
	rng.seed = VEIN_SEED
	for start: float in VEIN_ANGLES:
		var at := Vector2(CENTRE+cos(start)*VEIN_START,CENTRE+sin(start)*VEIN_START)
		for step in range(VEIN_STEPS):
			at += Vector2(cos(start),sin(start)+(rng.randf()-0.5)*VEIN_WOBBLE)
			draw_rect(Rect2(floorf(at.x),floorf(at.y),1,1),VEIN_COLOUR)
	if symbol!=null: draw_texture(symbol,(Vector2(CENTRE,CENTRE)-symbol.get_size()*0.5).floor())
