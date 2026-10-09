class_name InkControls
extends RefCounted
## The settings widgets of a codex page (A4.95), drawn in ink on whole page
## texels: a value to step through, a bar to fill and a binding slot with its
## input icon. Each is one focusable row or cell: keys, controller and mouse
## work alike (hover takes the focus, left and right change a value), and the
## focused one is red. They only report; the settings screen owns the values.

const ROW_HEIGHT := 11
## A row whose name and value do not fit side by side takes a second line.
const SECOND_LINE := 9
const SIDE_GAP := 6
## Small triangle marks beside a value that can be stepped.
const ARROW_REACH := 2
const ARROW_GAP := 3

## The codex font's baseline inside a row of `height` texels.
static func baseline(height: float) -> float:
	var font := DuskrootTypography.CODEX
	var size := DuskrootTypography.CODEX_SIZE
	return floorf((height-font.get_height(size))*0.5+font.get_ascent(size))

static func text_width(text: String) -> float:
	return DuskrootTypography.CODEX.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,DuskrootTypography.CODEX_SIZE).x

## A triangle pointing left (-1) or right (1), its tip at `tip`.
static func arrow(canvas: CanvasItem, tip: Vector2, direction: int, colour: Color) -> void:
	for step in range(ARROW_REACH+1):
		canvas.draw_rect(Rect2(tip.x-direction*step,tip.y-step,1,step*2+1),colour)

## A focusable row with its name on the left; the value sits on the right,
## on a second line when the two do not fit side by side.
class Row extends Control:
	var label := ""
	var disabled := false: set = set_disabled
	## Two lines whatever the widths: a page keeps its rows of one kind alike.
	var tall := false: set = set_tall

	func _init(text: String = "") -> void:
		label = text
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size.y = InkControls.ROW_HEIGHT
		mouse_entered.connect(func() -> void: if not disabled and is_visible_in_tree(): grab_focus())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		resized.connect(_fit)

	func set_disabled(value: bool) -> void:
		disabled = value
		focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
		queue_redraw()

	func set_tall(value: bool) -> void:
		tall = value
		_fit()

	## Width the value's side needs at most (overridden per widget).
	func value_width() -> float:
		return 0.0

	## True when name and value do not fit side by side in `width` texels.
	func needs_two_lines(width: float) -> bool:
		return InkControls.text_width(label)+InkControls.SIDE_GAP+value_width()>width

	func two_lines() -> bool:
		return tall or (size.x>0.0 and needs_two_lines(size.x))

	func _fit() -> void:
		custom_minimum_size.y = InkControls.ROW_HEIGHT+(InkControls.SECOND_LINE if two_lines() else 0)

	## Top of the line the value is drawn on.
	func value_top() -> float:
		return size.y-InkControls.ROW_HEIGHT

	func ink(resting: Color = CodexPage.INK) -> Color:
		if disabled: return CodexPage.INK_DIM
		return CodexPage.INK_RED if has_focus() else resting

	func draw_label() -> void:
		draw_string(DuskrootTypography.CODEX,Vector2(0,InkControls.baseline(InkControls.ROW_HEIGHT)),label,HORIZONTAL_ALIGNMENT_LEFT,-1,DuskrootTypography.CODEX_SIZE,ink())

	func sound(id: StringName) -> void:
		var audio := AudioDirector.of(self)
		if audio!=null: audio.play(id)

## A value out of a list: left and right step through it, a click steps on.
class Option extends Row:
	signal value_changed(index: int)

	var labels: Array = []
	var index := 0

	func _init(text: String = "", values: Array = [], selected: int = 0) -> void:
		super(text)
		labels = values
		index = clampi(selected,0,maxi(0,labels.size()-1))

	func value_width() -> float:
		var widest := 0.0
		for value: Variant in labels: widest = maxf(widest,InkControls.text_width(str(value)))
		return widest+2.0*(InkControls.ARROW_REACH+1+InkControls.ARROW_GAP)

	func step(direction: int) -> void:
		if disabled or labels.size()<2: return
		index = posmod(index+direction,labels.size())
		queue_redraw()
		sound(&"sfx_ui_slider")
		value_changed.emit(index)

	func _gui_input(event: InputEvent) -> void:
		var direction := 0
		if event.is_action_pressed("ui_left"): direction = -1
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_accept"): direction = 1
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT: direction = 1
		if direction==0: return
		accept_event()
		step(direction)

	func _draw() -> void:
		draw_label()
		if labels.is_empty(): return
		var value := str(labels[index])
		var steps := has_focus() and not disabled and labels.size()>1
		var right := size.x-(InkControls.ARROW_REACH+1+InkControls.ARROW_GAP if steps else 0)
		var width := InkControls.text_width(value)
		var top := value_top()
		draw_string(DuskrootTypography.CODEX,Vector2(right-width,top+InkControls.baseline(InkControls.ROW_HEIGHT)),value,HORIZONTAL_ALIGNMENT_LEFT,-1,DuskrootTypography.CODEX_SIZE,ink(CodexPage.INK_DARK))
		if not steps: return
		var middle := top+floorf(InkControls.ROW_HEIGHT*0.5)
		InkControls.arrow(self,Vector2(size.x-1,middle),1,CodexPage.INK_RED)
		InkControls.arrow(self,Vector2(right-width-InkControls.ARROW_GAP-1,middle),-1,CodexPage.INK_RED)

## A value between two ends as a bar of ink with its reading beside it: left
## and right move it a step, a click or a drag on the bar sets it.
class Bar extends Row:
	signal value_changed(value: float)

	const BAR_WIDTH := 34
	const BAR_HEIGHT := 5
	const READING_WIDTH := 22
	var low := 0.0
	var high := 1.0
	var step := 0.01
	var value := 0.0
	## value -> the text of the reading.
	var format := Callable()
	var _dragging := false
	var _last_tick := 0

	func _init(text: String = "", start: float = 0.0, lowest: float = 0.0, highest: float = 1.0, stride: float = 0.01, reading: Callable = Callable()) -> void:
		super(text)
		low = lowest
		high = highest
		step = stride
		format = reading
		value = clampf(start,low,high)

	func value_width() -> float:
		return BAR_WIDTH+READING_WIDTH

	func bar_rect() -> Rect2:
		return Rect2(size.x-READING_WIDTH-BAR_WIDTH,value_top()+floorf((InkControls.ROW_HEIGHT-BAR_HEIGHT)*0.5),BAR_WIDTH,BAR_HEIGHT)

	func set_value(next: float) -> void:
		var snapped_value := clampf(snappedf(next,step),low,high)
		if is_equal_approx(snapped_value,value): return
		value = snapped_value
		queue_redraw()
		# A drag steps many times a second: one tick per SLIDER_TICK_MS at most.
		var now := Time.get_ticks_msec()
		if now-_last_tick>=MenuStyle.SLIDER_TICK_MS:
			_last_tick = now
			sound(&"sfx_ui_slider")
		value_changed.emit(value)

	func _gui_input(event: InputEvent) -> void:
		if disabled: return
		if event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true):
			accept_event()
			set_value(value+(step if event.is_action_pressed("ui_right",true) else -step))
			return
		var click := event as InputEventMouseButton
		if click!=null and click.button_index==MOUSE_BUTTON_LEFT:
			_dragging = click.pressed and bar_rect().grow(2).has_point(click.position)
			if _dragging: _set_at(click.position.x)
			accept_event()
			return
		var motion := event as InputEventMouseMotion
		if motion!=null and _dragging: _set_at(motion.position.x)

	func _set_at(x: float) -> void:
		var bar := bar_rect()
		set_value(lerpf(low,high,clampf((x-bar.position.x-1.0)/(bar.size.x-2.0),0.0,1.0)))

	func _draw() -> void:
		draw_label()
		var bar := bar_rect()
		var colour := ink(CodexPage.INK_DARK)
		draw_rect(Rect2(bar.position,Vector2(bar.size.x,1)),colour)
		draw_rect(Rect2(bar.position+Vector2(0,bar.size.y-1),Vector2(bar.size.x,1)),colour)
		draw_rect(Rect2(bar.position,Vector2(1,bar.size.y)),colour)
		draw_rect(Rect2(bar.position+Vector2(bar.size.x-1,0),Vector2(1,bar.size.y)),colour)
		var filled := roundf((bar.size.x-2.0)*inverse_lerp(low,high,value))
		if filled>0.0: draw_rect(Rect2(bar.position+Vector2.ONE,Vector2(filled,bar.size.y-2.0)),ink())
		if not format.is_valid(): return
		var reading := str(format.call(value))
		draw_string(DuskrootTypography.CODEX,Vector2(size.x-InkControls.text_width(reading),value_top()+InkControls.baseline(InkControls.ROW_HEIGHT)),reading,HORIZONTAL_ALIGNMENT_LEFT,-1,DuskrootTypography.CODEX_SIZE,ink(CodexPage.INK_DARK))

## One slot of a binding: the input's ink icon (its text where the atlas has
## none, a dash when empty), the prompt while it listens. Accept or a click
## asks for a new input, delete or backspace for the action's default.
class Slot extends Control:
	signal pressed
	signal reset_requested

	const SIZE := Vector2(32,16)
	const EMPTY := "–"
	var input := ""
	var listening := false
	var prompt := ""

	func _init(bound: String = "", waiting: bool = false, waiting_text: String = "") -> void:
		input = bound
		listening = waiting
		prompt = waiting_text
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = SIZE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_entered.connect(func() -> void: if is_visible_in_tree(): grab_focus())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if event.is_action_pressed("ui_accept") or (click!=null and click.pressed and click.button_index==MOUSE_BUTTON_LEFT):
			accept_event()
			pressed.emit()
		elif event.is_action_pressed("ui_text_delete") or event.is_action_pressed("ui_text_backspace"):
			accept_event()
			reset_requested.emit()

	func _draw() -> void:
		var marked := has_focus() or listening
		if marked: draw_rect(Rect2(0,size.y-1,size.x,1),CodexPage.INK_RED)
		var icon: Texture2D = null if listening else InputIcons.texture(input,InputIcons.STYLE_INK,InputIcons.VARIANT_FOCUS if has_focus() else InputIcons.VARIANT_NORMAL)
		if icon!=null:
			draw_texture(icon,((size-icon.get_size())*0.5).floor())
			return
		var text := prompt if listening else (EMPTY if input=="" else SettingsSchema.input_label(input))
		var colour := CodexPage.INK_RED if marked else (CodexPage.INK_DIM if input=="" else CodexPage.INK_DARK)
		draw_string(DuskrootTypography.CODEX,Vector2(floorf((size.x-InkControls.text_width(text))*0.5),InkControls.baseline(size.y)),text,HORIZONTAL_ALIGNMENT_LEFT,-1,DuskrootTypography.CODEX_SIZE,colour)

## A page turner: a small triangle to the earlier (-1) or the later (1) page.
class Turn extends CodexPage.InkButton:
	const SIDE := 9
	var direction := 1

	func _init(towards: int = 1) -> void:
		super("",CodexPage.INK)
		direction = towards
		custom_minimum_size = Vector2(SIDE,SIDE)

	func _draw() -> void:
		var colour := CodexPage.INK_DIM if disabled else (CodexPage.INK_RED if has_focus() else ink_colour)
		var middle := (size*0.5).floor()
		InkControls.arrow(self,middle+Vector2(direction*InkControls.ARROW_REACH*0.5,0).floor(),direction,colour)
