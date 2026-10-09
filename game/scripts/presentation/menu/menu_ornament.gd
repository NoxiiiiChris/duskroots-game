class_name MenuOrnament
extends Control
## Codex ornament of the floating screens (menu codex mockup v3): two bronze
## hairlines that fade out at both ends, a small bronze diamond between them
## and a rift spark inside it that breathes on the world's beat. Drawn in
## code on whole pixels; the spark is its own child, so breathing only
## changes that child's alpha and never redraws the lines.

const DEFAULT_WIDTH := 300
const HEIGHT := 11
const MID_ROW := 5
## Half the diamond's width and height (pixels from its centre).
const DIAMOND_REACH := 5
const SPARK_REACH := 2
## Gap between a hairline and the diamond.
const LINE_GAP := 8
const LINE_ALPHA := 0.7
## A hairline is fully bronze between these shares of its length.
const LINE_FULL_FROM := 0.3
const LINE_FULL_TO := 0.7
const DIAMOND_FILL := Color("1b1428")
const SPARK := Color("6ff2e0")
const BREATH_SECONDS := 4.0
const BREATH_LOW := 0.35
const BREATH_HIGH := 0.95

var breathing := true
var _spark: Control
var _clock := 0.0

func _init(width: int = DEFAULT_WIDTH) -> void:
	custom_minimum_size = Vector2(width,HEIGHT)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spark = Control.new()
	_spark.name = "Spark"
	_spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spark.draw.connect(_draw_spark)
	_spark.modulate.a = BREATH_LOW
	add_child(_spark)

func _process(delta: float) -> void:
	if breathing: advance(delta)

## Steps the breath on the beat (tests call it without a scene tree).
func advance(seconds: float) -> void:
	var before := MedallionOrbit.beats_in(_clock)
	_clock += seconds
	if MedallionOrbit.beats_in(_clock)==before: return
	_spark.modulate.a = spark_alpha()

## The spark's alpha at the current beat: a slow sine between low and high.
func spark_alpha() -> float:
	var time := MedallionOrbit.beats_in(_clock)*MedallionOrbit.BEAT_SECONDS
	return lerpf(BREATH_LOW,BREATH_HIGH,0.5-0.5*cos(time*TAU/BREATH_SECONDS))

func _draw() -> void:
	var centre := Vector2i(floori(size.x*0.5),MID_ROW)
	var line := centre.x-DIAMOND_REACH-LINE_GAP
	for x in range(maxi(0,line)):
		var share := (x+0.5)/float(line)
		var strength := clampf(share/LINE_FULL_FROM,0.0,1.0)*clampf((1.0-share)/(1.0-LINE_FULL_TO),0.0,1.0)
		var colour := Color(MenuStyle.BRONZE,LINE_ALPHA*strength)
		draw_rect(Rect2(x,centre.y,1,1),colour)
		draw_rect(Rect2(centre.x+DIAMOND_REACH+LINE_GAP+(line-1-x),centre.y,1,1),colour)
	_draw_diamond(self,centre,DIAMOND_REACH,MenuStyle.BRONZE)
	_draw_diamond(self,centre,DIAMOND_REACH-1,DIAMOND_FILL)

func _draw_spark() -> void:
	_draw_diamond(_spark,Vector2i(floori(size.x*0.5),MID_ROW),SPARK_REACH,SPARK)

## A filled pixel diamond: rows that narrow by one pixel per step from the centre.
static func _draw_diamond(canvas: CanvasItem, centre: Vector2i, reach: int, colour: Color) -> void:
	for dy in range(-reach,reach+1):
		var half := reach-absi(dy)
		canvas.draw_rect(Rect2(centre.x-half,centre.y+dy,half*2+1,1),colour)
