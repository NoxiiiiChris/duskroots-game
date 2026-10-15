class_name LoadBar
extends Control
## Loading bar of the Dämmerkodex loading screen (user 2026-10-15: Codex art,
## variant A, `BarParts`): a bronze frame with diamond caps, rift energy from
## blue to teal standing as a liquid in its track (the shared bar liquid
## shader: it moves on the world's beat on the graphics chip, nothing is
## redrawn for it), the rift crystal riding at the head of the fill, and phase
## marks standing on the frame at the borders between the loading phases, lit
## once passed. Drawn at pixel_scale screen units per texel, no
## anti-aliasing. Missing art fails closed: nothing is drawn.
##
## The bar never moves backwards. Presentation only: the loader reports its
## progress, this shows it.

const DEFAULT_PIXEL_SCALE := 2
## A float32 weight sum is not exact: a border counts as passed this close.
const MARK_EPSILON := 0.00001
## The bar's liquid rocks apart from the HUD's.
const LIQUID_PHASE := 0.7

## Whole-number multiple of the texel (screen units per texel).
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
var _passed := 0
var _fill: TextureRect
var _crystal: TextureRect

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The loading screen reads every bar part, so the HUD reads none in play.
	BarParts.load_all()
	_fill = _part_node("Fill",BarParts.LOAD_FILL)
	_fill.material = BarParts.liquid(Color.WHITE,true,LIQUID_PHASE)
	_crystal = _part_node("Crystal",BarParts.LOAD_CRYSTAL)
	_apply_scale()

## The bar's box in texels: the frame, the marks above it and the crystal
## over it; the frame's top left is at (0, -position.y). Empty without art.
static func box() -> Rect2i:
	var frame := BarParts.part(BarParts.LOAD_FRAME)
	var track := BarParts.track(BarParts.LOAD)
	if frame==null or track==Rect2i(): return Rect2i()
	var top := 0
	var bottom := frame.get_height()
	var mark := BarParts.part(BarParts.LOAD_MARK_DULL)
	if mark!=null: top = mini(top,track.position.y-mark.get_height())
	var crystal := BarParts.part(BarParts.LOAD_CRYSTAL)
	if crystal!=null:
		top = mini(top,_crystal_top(track,crystal.get_height()))
		bottom = maxi(bottom,_crystal_top(track,crystal.get_height())+crystal.get_height())
	return Rect2i(0,top,frame.get_width(),bottom-top)

## The track's width in texels: the fill's columns at full value.
static func inner_width() -> int:
	return BarParts.track(BarParts.LOAD).size.x

## The crystal stands on the track's middle row.
static func _crystal_top(track: Rect2i, height: int) -> int:
	@warning_ignore("integer_division")
	return track.position.y+track.size.y/2-height/2

## The phase shares of the whole load (they should sum to 1; a different sum is
## scaled to 1). The marks stand at the cumulative borders, not after the last.
func configure(weights: PackedFloat32Array) -> void:
	_borders = PackedFloat64Array()
	_mark_columns = PackedInt32Array()
	var track := BarParts.track(BarParts.LOAD)
	var total := 0.0
	for weight: float in weights: total += maxf(0.0,weight)
	if total>0.0:
		var border := 0.0
		for index: int in weights.size()-1:
			border += maxf(0.0,weights[index])/total
			_borders.append(border)
			_mark_columns.append(track.position.x+roundi(track.size.x*border))
	_passed = passed_marks()
	queue_redraw()

## Sets the fill, clamped to 0..1. A value below the current one is ignored
## until reset(); so is a value that is no number.
func set_value(new_value: float) -> void:
	if is_nan(new_value): return
	_value = maxf(_value,clampf(new_value,0.0,1.0))
	_show_value()

## Back to an empty bar (a new load).
func reset() -> void:
	_value = 0.0
	_show_value()

## How many phase borders the fill has reached.
func passed_marks() -> int:
	var passed := 0
	for index: int in _borders.size():
		if _is_passed(index): passed += 1
	return passed

## Border of each mark as a share of the whole (cumulative, without the last).
func mark_borders() -> PackedFloat64Array:
	return _borders

## Column of each mark in the frame (texels).
func mark_columns() -> PackedInt32Array:
	return _mark_columns

## Fill columns at the current value.
func filled_columns() -> int:
	return roundi(inner_width()*_value)

## The liquid's material (its level follows the value).
func liquid() -> ShaderMaterial:
	return _fill.material as ShaderMaterial

## The crystal's position in the control (screen units), for tests.
func crystal_at() -> Vector2:
	return _crystal.position

func set_pixel_scale(new_scale: int) -> void:
	pixel_scale = maxi(1,new_scale)
	_apply_scale()

func _apply_scale() -> void:
	custom_minimum_size = Vector2(box().size)*pixel_scale
	var track := BarParts.track(BarParts.LOAD)
	_fill.position = Vector2(track.position+_frame_at())*pixel_scale
	_fill.size = Vector2(track.size)*pixel_scale
	if _crystal.texture!=null: _crystal.size = _crystal.texture.get_size()*pixel_scale
	_show_value()

## Liquid level and crystal follow the value; the frame redraws only when a
## mark lights up or goes out.
func _show_value() -> void:
	liquid().set_shader_parameter("level",_value)
	var track := BarParts.track(BarParts.LOAD)
	_crystal.visible = _crystal.texture!=null and _value>0.0 and track!=Rect2i()
	if _crystal.visible:
		var head := track.position.x+filled_columns()
		var top := _crystal_top(track,_crystal.texture.get_height())
		@warning_ignore("integer_division")
		var left := head-_crystal.texture.get_width()/2
		_crystal.position = Vector2(Vector2i(left,top)+_frame_at())*pixel_scale
	var passed := passed_marks()
	if passed!=_passed:
		_passed = passed
		queue_redraw()

## The frame's top left in the control (texels).
func _frame_at() -> Vector2i:
	return Vector2i(0,-box().position.y)

func _is_passed(index: int) -> bool:
	return _value+MARK_EPSILON>=_borders[index]

func _part_node(node_name: String, part: String) -> TextureRect:
	var node := TextureRect.new()
	node.name = node_name
	node.texture = BarParts.part(part)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	return node

# --- drawing ----------------------------------------------------------------

func _draw() -> void:
	var frame := BarParts.part(BarParts.LOAD_FRAME)
	var track := BarParts.track(BarParts.LOAD)
	if frame==null or track==Rect2i(): return
	var at := _frame_at()
	var p := float(pixel_scale)
	draw_texture_rect(frame,Rect2(Vector2(at)*p,frame.get_size()*p),false)
	for index: int in _mark_columns.size():
		var mark := BarParts.part(BarParts.LOAD_MARK_LIT if _is_passed(index) else BarParts.LOAD_MARK_DULL)
		if mark==null: continue
		@warning_ignore("integer_division")
		var corner := Vector2i(_mark_columns[index]-mark.get_width()/2,track.position.y-mark.get_height())+at
		draw_texture_rect(mark,Rect2(Vector2(corner)*p,mark.get_size()*p),false)
