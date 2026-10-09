class_name LoadBar
extends Control
## Loading bar of the Dämmerkodex loading screen (menu codex upgrade, user-
## approved mockup): a bronze frame round a dark track, a fill that runs from
## blue to teal with a moving highlight, phase marks above and below the frame
## at the borders between the loading phases and the rift crystal at the head
## of the fill. Drawn in code as filled rects of one logical pixel (pixel_scale
## screen units): no textures, no anti-aliasing.
##
## The bar never moves backwards. It animates on the world's 100 ms beat: the
## highlight moves and the control redraws once per beat (_process feeds
## advance(); tests step time through advance() without a scene tree).
## Presentation only: the loader reports its progress, this shows it.

const BEAT_SECONDS := MedallionOrbit.BEAT_SECONDS

## Logical pixel grid.
const GRID_WIDTH := 200
const GRID_HEIGHT := 16
const DEFAULT_PIXEL_SCALE := 2
## Frame: it spans X_LEFT..X_RIGHT with edge lines EDGE pixels thick; the track
## lies between them, Y_TOP..Y_BOTTOM is its height.
const FRAME_MARGIN := 6
const X_LEFT := FRAME_MARGIN
const X_RIGHT := GRID_WIDTH-FRAME_MARGIN
const Y_TOP := 5
const Y_BOTTOM := 11
const EDGE := 1
## The backing reaches beyond the frame by these pixels.
const BACKING_SIDE := 1
const BACKING_HEIGHT := 2
## Fill columns at full value.
const INNER_WIDTH := X_RIGHT-X_LEFT-2*EDGE
const TRACK_LEFT := X_LEFT+EDGE

const BACKING_COLOUR := Color("1a0f08")
const TRACK_COLOUR := Color("0b0e1e")
const FILL_START := Color("587fff")
const FILL_END := Color("6ff2e0")
const SHADE_COLOUR := Color(0.0,0.0,20.0/255.0,0.28)
const HIGHLIGHT_BRIGHT := 0.55
const HIGHLIGHT_DIM := 0.22
## The highlight crawls this many columns per second; every HIGHLIGHT_PERIOD-th
## column is bright.
const HIGHLIGHT_SPEED := 14.0
const HIGHLIGHT_PERIOD := 9
const MARK_OPEN := MedallionOrbit.BRONZE_MID
const MARK_PASSED := MedallionOrbit.RIFT
## Marks: a one pixel stub with a three pixel bar, above and below the frame.
const MARK_STUB_HEIGHT := 2
const MARK_STUB_REACH := 4
const MARK_BAR_REACH := 3
const MARK_STUB_TOP := Y_TOP-MARK_STUB_REACH
const MARK_BAR_TOP := Y_TOP-MARK_BAR_REACH
const MARK_GAP_BELOW := 2
const MARK_STUB_BOTTOM := Y_BOTTOM+MARK_GAP_BELOW
const MARK_BAR_WIDTH := 3
## A float32 weight sum is not exact: a border counts as passed this close.
const MARK_EPSILON := 0.00001
const HEAD_SHAPE: Array[String] = ["..X..",".XXX.","XXLXX",".XXX.","..X.."]
const HEAD_CENTRE_Y := 8
const HEAD_OFFSET := Vector2i(-2,-2)

## Whole-number multiple of the logical pixel (screen units per grid pixel).
var pixel_scale: int = DEFAULT_PIXEL_SCALE: set = set_pixel_scale
## Fill, 0..1; it only grows until reset().
var value: float:
	get:
		return _value
	set(new_value):
		set_value(new_value)

var _value := 0.0
var _borders := PackedFloat64Array()
var _mark_columns := PackedInt32Array()
var _beats := 0
var _beat_clock := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_scale()

func _process(delta: float) -> void:
	advance(delta)

## The phase shares of the whole load (they should sum to 1; a different sum is
## scaled to 1). The marks stand at the cumulative borders, not after the last.
func configure(weights: PackedFloat32Array) -> void:
	_borders = PackedFloat64Array()
	_mark_columns = PackedInt32Array()
	var total := 0.0
	for weight: float in weights: total += maxf(0.0,weight)
	if total>0.0:
		var border := 0.0
		for index: int in weights.size()-1:
			border += maxf(0.0,weights[index])/total
			_borders.append(border)
			_mark_columns.append(roundi(TRACK_LEFT+INNER_WIDTH*border))
	queue_redraw()

## Sets the fill, clamped to 0..1. A value below the current one is ignored
## until reset(); so is a value that is no number.
func set_value(new_value: float) -> void:
	if is_nan(new_value): return
	_value = maxf(_value,clampf(new_value,0.0,1.0))

## Back to an empty bar (a new load).
func reset() -> void:
	_value = 0.0
	queue_redraw()

## How many phase borders the fill has reached.
func passed_marks() -> int:
	var passed := 0
	for index: int in _borders.size():
		if _is_passed(index): passed += 1
	return passed

## Border of each mark as a share of the whole (cumulative, without the last).
func mark_borders() -> PackedFloat64Array:
	return _borders

## Grid column of each mark.
func mark_columns() -> PackedInt32Array:
	return _mark_columns

## Fill columns drawn at the current value.
func filled_columns() -> int:
	return roundi(INNER_WIDTH*_value)

## How far the highlight has crawled (columns).
func highlight_shift() -> int:
	return floori(_beats*BEAT_SECONDS*HIGHLIGHT_SPEED)

## Steps time by whole beats (a rest remainder is kept) and redraws once when a
## beat passed.
func advance(seconds: float) -> void:
	if seconds<=0.0: return
	_beat_clock += seconds
	var beats := MedallionOrbit.beats_in(_beat_clock)
	if beats==0: return
	_beat_clock = maxf(0.0,_beat_clock-beats*BEAT_SECONDS)
	_beats += beats
	queue_redraw()

func set_pixel_scale(new_scale: int) -> void:
	pixel_scale = maxi(1,new_scale)
	_apply_scale()

func _apply_scale() -> void:
	custom_minimum_size = Vector2(GRID_WIDTH,GRID_HEIGHT)*pixel_scale
	queue_redraw()

func _is_passed(index: int) -> bool:
	return _value+MARK_EPSILON>=_borders[index]

# --- drawing ----------------------------------------------------------------

func _draw() -> void:
	var span := X_RIGHT-X_LEFT
	var height := Y_BOTTOM-Y_TOP
	_fill(X_LEFT-BACKING_SIDE,Y_TOP-BACKING_HEIGHT,span+2*BACKING_SIDE,height+2*BACKING_HEIGHT,BACKING_COLOUR)
	_fill(X_LEFT,Y_TOP-EDGE,span,EDGE,MedallionOrbit.BRONZE_MID)
	_fill(X_LEFT,Y_BOTTOM,span,EDGE,MedallionOrbit.BRONZE_DARK)
	_fill(X_LEFT,Y_TOP-EDGE,EDGE,height+2*EDGE,MedallionOrbit.BRONZE_LIGHT)
	_fill(X_RIGHT-EDGE,Y_TOP-EDGE,EDGE,height+2*EDGE,MedallionOrbit.BRONZE_DARK)
	_fill(TRACK_LEFT,Y_TOP,INNER_WIDTH,height,TRACK_COLOUR)
	var fill := filled_columns()
	var shift := highlight_shift()
	for column: int in fill:
		var x := TRACK_LEFT+column
		_fill(x,Y_TOP,1,height,FILL_START.lerp(FILL_END,float(column)/INNER_WIDTH))
		var bright := (column+shift)%HIGHLIGHT_PERIOD==0
		_fill(x,Y_TOP,1,1,Color(Color.WHITE,HIGHLIGHT_BRIGHT if bright else HIGHLIGHT_DIM))
		_fill(x,Y_BOTTOM-EDGE,1,1,SHADE_COLOUR)
	for index: int in _mark_columns.size():
		_draw_mark(_mark_columns[index],MARK_PASSED if _is_passed(index) else MARK_OPEN)
	if _value>0.0:
		MedallionOrbit.draw_crystal(self,HEAD_SHAPE,Vector2i(TRACK_LEFT+fill,HEAD_CENTRE_Y)+HEAD_OFFSET,pixel_scale)

## A phase mark above and below the frame.
func _draw_mark(x: int, colour: Color) -> void:
	_fill(x,MARK_STUB_TOP,1,MARK_STUB_HEIGHT,colour)
	_fill(x-1,MARK_BAR_TOP,MARK_BAR_WIDTH,1,colour)
	_fill(x,MARK_STUB_BOTTOM,1,MARK_STUB_HEIGHT,colour)
	_fill(x-1,MARK_STUB_BOTTOM,MARK_BAR_WIDTH,1,colour)

func _fill(x: int, y: int, width: int, height: int, colour: Color) -> void:
	MedallionOrbit.fill_cell(self,Vector2i(x,y),Vector2i(width,height),pixel_scale,colour)
