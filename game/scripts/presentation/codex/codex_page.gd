class_name CodexPage
extends Control
## One page of the codex (A4.95): ink on parchment. A page is a padded
## column of small widgets in the codex pixel font, built by the calls below;
## it lives in a page viewport of a CodexBook, one glyph pixel per texel.
## Pages draw opaque ink only: the book's shader shows page pixels as they
## are, in the tone the frame gives them.

## The key focus left the page sideways (-1 left, +1 right): the book hands
## it to the other page.
signal edge(direction: int)

const INK := Color("7a4b27")
const INK_DARK := Color("4e2f18")
const INK_DIM := Color("a88a64")
const INK_RED := Color("9b3434")
## A marked row: dark ink at 14 % over the parchment, mixed (opaque).
const ROW_MARK := Color("ceb98c")
const MARGIN_SIDE := 15
const MARGIN_TOP := 16
const MARGIN_BOTTOM := 14
const ROW_GAP := 5
const RULE_HEIGHT := 5
const RULE_DIAMOND := 2
## Glyph pixels per texel of a large title.
## Between a caption and its field, and between a field and the button beside it.
const CAPTION_GAP := 1
const BESIDE_GAP := 4
const TITLE_SCALE := 2
const DEFAULT_WIDTH := 172
## A scrolling page's mark in the side margin: a thin ink bar showing which
## part of the column the sheet holds (texels: its width, its gap to the
## column, its shortest length).
const SCROLL_MARK_WIDTH := 1
const SCROLL_MARK_GAP := 5
const SCROLL_MARK_MIN := 6

var column: VBoxContainer
## The column's scroller on a page made scrollable (null otherwise).
var scroll: ScrollContainer
var _margin: MarginContainer
## Texels across (the book's page width).
var page_width := DEFAULT_WIDTH
var _focus: Control

func _init(width: int = DEFAULT_WIDTH) -> void:
	page_width = width
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left",MARGIN_SIDE)
	margin.add_theme_constant_override("margin_right",MARGIN_SIDE)
	margin.add_theme_constant_override("margin_top",MARGIN_TOP)
	margin.add_theme_constant_override("margin_bottom",MARGIN_BOTTOM)
	add_child(margin)
	_margin = margin
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation",ROW_GAP)
	margin.add_child(column)

## Lets the column scroll inside the sheet when its rows outgrow it (the
## settings' pages): by the wheel, and by the key focus, which the view
## follows. No scroll bar: a thin ink mark in the side margin shows where the
## sheet stands, and only while there is something to scroll.
func make_scrollable() -> void:
	if scroll!=null: return
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_margin.remove_child(column)
	_margin.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var bar := scroll.get_v_scroll_bar()
	bar.value_changed.connect(func(_value: float) -> void: queue_redraw())
	bar.changed.connect(queue_redraw)

## How far the column can still be scrolled (texels; 0 on a page that fits).
func scroll_room() -> float:
	if scroll==null: return 0.0
	return maxf(0.0,column.get_combined_minimum_size().y-scroll.size.y)

func _draw() -> void:
	var room := scroll_room()
	if room<=0.0: return
	var view := scroll.size.y
	var length := maxf(SCROLL_MARK_MIN,floorf(view*view/(view+room)))
	var top := MARGIN_TOP+floorf((view-length)*clampf(scroll.scroll_vertical/room,0.0,1.0))
	draw_rect(Rect2(page_width-MARGIN_SIDE+SCROLL_MARK_GAP,top,SCROLL_MARK_WIDTH,length),INK_DIM)

# --- texts ------------------------------------------------------------------

## A line of ink in the codex font.
static func ink(text: String, colour: Color = INK, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = alignment
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",DuskrootTypography.CODEX)
	label.add_theme_font_size_override("font_size",DuskrootTypography.CODEX_SIZE)
	label.add_theme_color_override("font_color",colour)
	label.add_theme_constant_override("line_spacing",0)
	return label

## Chapter line in red with the ink rule below it.
func heading(text: String) -> Label:
	var label := ink(text,INK_RED,HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(label)
	rule()
	return label

## A large centred title; a long one falls back to the normal size.
func title(text: String) -> Label:
	var label := ink(text,INK_DARK,HORIZONTAL_ALIGNMENT_CENTER)
	var width := DuskrootTypography.CODEX.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,DuskrootTypography.CODEX_SIZE).x
	if width*TITLE_SCALE>page_width-2*MARGIN_SIDE:
		column.add_child(label)
		return label
	# The bitmap font has one size: a scaled label inside a holder of its size.
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(0,DuskrootTypography.CODEX_SIZE*TITLE_SCALE)
	column.add_child(holder)
	label.scale = Vector2.ONE*TITLE_SCALE
	holder.add_child(label)
	holder.resized.connect(func() -> void:
		label.size = Vector2(holder.size.x/TITLE_SCALE,DuskrootTypography.CODEX_SIZE)
		label.position = Vector2.ZERO)
	return label

func line(text: String, colour: Color = INK, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := ink(text,colour,alignment)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	return label

## Name on the left, value on the right.
func pair(caption: String, value: String) -> Label:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var name_label := ink(caption,INK_DIM)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value_label := ink(value,INK_DARK,HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(value_label)
	return value_label

## Hairline with a small diamond in its middle.
func rule() -> Control:
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(0,RULE_HEIGHT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		var middle := Vector2i(floori(mark.size.x*0.5),RULE_HEIGHT>>1)
		var reach := middle.x-RULE_DIAMOND-2
		mark.draw_rect(Rect2(0,middle.y,reach,1),Color(INK,1.0))
		mark.draw_rect(Rect2(middle.x+RULE_DIAMOND+3,middle.y,reach,1),Color(INK,1.0))
		for dy in range(-RULE_DIAMOND,RULE_DIAMOND+1):
			var half := RULE_DIAMOND-absi(dy)
			mark.draw_rect(Rect2(middle.x-half,middle.y+dy,half*2+1,1),INK))
	column.add_child(mark)
	return mark

## A wrapped note in dim ink, left aligned.
func note(text: String) -> Label:
	return line(text,INK_DIM,HORIZONTAL_ALIGNMENT_LEFT)

## A field with its dim caption close above it; `beside` (a small button)
## shares the field's row and is reached with down from the field.
func captioned_field(caption_text: String, value: String, placeholder: String, limit: int, beside: Control = null) -> LineEdit:
	var block := VBoxContainer.new()
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_theme_constant_override("separation",CAPTION_GAP)
	column.add_child(block)
	block.add_child(ink(caption_text,INK_DIM))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",BESIDE_GAP)
	block.add_child(row)
	var edit := InkField.new(value,placeholder,limit)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.focus_entered.connect(func() -> void: _focus = edit)
	row.add_child(edit)
	if beside!=null:
		beside.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		beside.focus_entered.connect(func() -> void: _focus = beside)
		row.add_child(beside)
		# The field keeps left and right for its caret.
		edit.focus_neighbor_bottom = edit.get_path_to(beside)
		beside.focus_neighbor_top = beside.get_path_to(edit)
		beside.focus_neighbor_left = beside.get_path_to(edit)
	return edit

## A row to pick from a list, with a colour mark; `marked` shows the choice.
func choice(text: String, mark: Color, callback: Callable) -> InkChoice:
	var row := InkChoice.new(text,mark)
	row.pressed.connect(callback)
	row.focus_entered.connect(func() -> void: _focus = row)
	column.add_child(row)
	return row

## A centred row of element symbols to pick from; returns element -> InkSymbol.
func symbol_row(elements: Array, callback: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",BESIDE_GAP)
	column.add_child(row)
	var result := {}
	for element: String in elements:
		var entry := InkSymbol.new(element)
		entry.pressed.connect(callback.bind(element))
		entry.focus_entered.connect(func() -> void: _focus = entry)
		row.add_child(entry)
		result[element] = entry
	return result

## Takes the free height, so what follows sits at the bottom.
func spacer() -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)

func add(control: Control) -> Control:
	column.add_child(control)
	return control

# --- widgets ----------------------------------------------------------------

## A centred text button; `quiet` ones (Back) are lighter ink.
func button(text: String, callback: Callable, quiet: bool = false) -> InkButton:
	var result := InkButton.new(text,INK if quiet else INK_DARK)
	result.pressed.connect(callback)
	result.focus_entered.connect(func() -> void: _focus = result)
	column.add_child(result)
	return result

## The widget that takes the key focus when the page becomes active: the one
## that had it last, else the first that can.
func take_focus() -> void:
	if _focus!=null and is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()
		return
	var first := _first_focusable(self)
	if first!=null: first.grab_focus()

func remember_focus(control: Control) -> void:
	_focus = control

func _first_focusable(node: Node) -> Control:
	for child: Node in node.get_children():
		if child is Control and child.focus_mode==Control.FOCUS_ALL and child.is_visible_in_tree(): return child
		var deeper := _first_focusable(child)
		if deeper!=null: return deeper
	return null

func _unhandled_input(event: InputEvent) -> void:
	# No neighbour took a sideways step: the focus leaves the page.
	for pair_of: Array in [["ui_left",-1],["ui_right",1]]:
		if event.is_action_pressed(pair_of[0]):
			get_viewport().set_input_as_handled()
			edge.emit(pair_of[1])
			return

## Text button in ink: red with a diamond in front while it has the focus.
## Hover takes the focus, so mouse, keys and controller agree.
class InkButton extends Button:
	const MARK_REACH := 2
	const MARK_GAP := 3
	var ink_colour := CodexPage.INK_DARK

	func _init(label_text: String = "", colour: Color = CodexPage.INK_DARK) -> void:
		text = label_text
		ink_colour = colour
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		flat = true
		focus_mode = Control.FOCUS_ALL
		alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_theme_font_override("font",DuskrootTypography.CODEX)
		add_theme_font_size_override("font_size",DuskrootTypography.CODEX_SIZE)
		for style: String in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
			add_theme_stylebox_override(style,StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void: if not disabled and is_visible_in_tree(): grab_focus())
		focus_entered.connect(_restyle)
		focus_exited.connect(_restyle)
		pressed.connect(func() -> void: _sound(&"sfx_ui_click"))
		_restyle()

	## A button that cannot be used now: dim, and the focus passes it by.
	func set_usable(usable: bool) -> void:
		disabled = not usable
		focus_mode = Control.FOCUS_ALL if usable else Control.FOCUS_NONE
		_restyle()

	func _restyle() -> void:
		var colour := CodexPage.INK_RED if has_focus() and not disabled else (CodexPage.INK_DIM if disabled else ink_colour)
		for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
			add_theme_color_override(key,colour)
		queue_redraw()

	func _draw() -> void:
		if not has_focus() or disabled: return
		var width := get_theme_font("font").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,get_theme_font_size("font_size")).x
		var centre := Vector2i(floori((size.x-width)*0.5)-MARK_GAP-MARK_REACH,floori(size.y*0.5))
		for dy in range(-MARK_REACH,MARK_REACH+1):
			var half := MARK_REACH-absi(dy)
			draw_rect(Rect2(centre.x-half,centre.y+dy,half*2+1,1),CodexPage.INK)

	func _sound(id: StringName) -> void:
		var audio := AudioDirector.of(self)
		if audio!=null: audio.play(id)

## A small die in ink (roll again): outlined, red while it has the focus.
class InkDice extends InkButton:
	const SIDE := 11
	## Pip positions of a five, in texels from the die's corner.
	const PIPS := [Vector2i(2,2),Vector2i(7,2),Vector2i(4,4),Vector2i(2,7),Vector2i(7,7)]
	const PIP := 2

	func _init() -> void:
		super("",CodexPage.INK)
		custom_minimum_size = Vector2(SIDE,SIDE)

	func _draw() -> void:
		var colour := CodexPage.INK_RED if has_focus() and not disabled else ink_colour
		var corner := Vector2i(floori((size.x-SIDE)*0.5),floori((size.y-SIDE)*0.5))
		draw_rect(Rect2(corner.x+1,corner.y,SIDE-2,1),colour)
		draw_rect(Rect2(corner.x+1,corner.y+SIDE-1,SIDE-2,1),colour)
		draw_rect(Rect2(corner.x,corner.y+1,1,SIDE-2),colour)
		draw_rect(Rect2(corner.x+SIDE-1,corner.y+1,1,SIDE-2),colour)
		for pip: Vector2i in PIPS: draw_rect(Rect2(corner+pip,Vector2i(PIP,PIP)),colour)

## Text field in ink: an ink underline, red while it has the focus.
class InkField extends LineEdit:
	const HEIGHT := 11
	const PAD := 2

	func _init(value: String = "", placeholder: String = "", limit: int = 0) -> void:
		text = value
		placeholder_text = placeholder
		max_length = limit
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		custom_minimum_size.y = HEIGHT
		context_menu_enabled = false
		caret_blink = true
		add_theme_font_override("font",DuskrootTypography.CODEX)
		add_theme_font_size_override("font_size",DuskrootTypography.CODEX_SIZE)
		add_theme_color_override("font_color",CodexPage.INK_DARK)
		add_theme_color_override("font_placeholder_color",CodexPage.INK_DIM)
		add_theme_color_override("caret_color",CodexPage.INK_RED)
		add_theme_color_override("selection_color",CodexPage.ROW_MARK)
		add_theme_color_override("font_selected_color",CodexPage.INK_DARK)
		add_theme_stylebox_override("normal",_line(CodexPage.INK,Color(0,0,0,0)))
		add_theme_stylebox_override("read_only",_line(CodexPage.INK_DIM,Color(0,0,0,0)))
		add_theme_stylebox_override("focus",_line(CodexPage.INK_RED,CodexPage.ROW_MARK))
		mouse_entered.connect(func() -> void: if is_visible_in_tree(): grab_focus())
		# A focused field takes text at once, with keys and controller too.
		focus_entered.connect(func() -> void: if editable and not is_editing(): edit())

	static func _line(colour: Color, ground: Color) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = ground
		style.border_color = colour
		style.border_width_bottom = 1
		style.content_margin_left = PAD
		style.content_margin_right = PAD
		style.anti_aliasing = false
		return style

## An element's symbol to pick: a pen drawing, in the element's colour on a
## marked ground when it is the choice, a red line below while it has the focus.
class InkSymbol extends Button:
	const PAD := 1
	const FOCUS_LINE := 1
	var element := ""
	var marked := false: set = set_marked

	func _init(id: String = "") -> void:
		element = id
		flat = true
		focus_mode = Control.FOCUS_ALL
		var side := ElementSymbols.side()+2*PAD
		custom_minimum_size = Vector2(side,side+FOCUS_LINE+PAD)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for style: String in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
			add_theme_stylebox_override(style,StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void: if is_visible_in_tree(): grab_focus())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		pressed.connect(func() -> void:
			var audio := AudioDirector.of(self)
			if audio!=null: audio.play(&"sfx_ui_click"))

	func set_marked(value: bool) -> void:
		marked = value
		queue_redraw()

	func _draw() -> void:
		var side := ElementSymbols.side()+2*PAD
		if marked: draw_rect(Rect2(0,0,side,side),CodexPage.ROW_MARK)
		var symbol := ElementSymbols.texture(element,ElementSymbols.STYLE_ELEMENT if marked else ElementSymbols.STYLE_INK)
		if symbol!=null: draw_texture(symbol,Vector2(PAD,PAD))
		if has_focus(): draw_rect(Rect2(PAD,side+PAD,side-2*PAD,FOCUS_LINE),CodexPage.INK_RED)

## A list row in ink: a colour mark in front (none for a clear colour), a
## marked ground and a red pointer when it is the choice, red text while it
## has the focus; `tail` is a dim note at the row's right end (a count).
class InkChoice extends Button:
	const SWATCH := 5
	const SWATCH_LEFT := 3
	const TEXT_LEFT := 12
	const PLAIN_LEFT := 3
	const POINTER_REACH := 2
	const POINTER_RIGHT := 5
	const TAIL_GAP := 5
	var mark := Color.WHITE
	var marked := false: set = set_marked
	var indent := 0: set = set_indent
	var tail := "": set = set_tail

	func _init(label_text: String = "", colour: Color = Color.WHITE) -> void:
		text = label_text
		mark = colour
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		flat = true
		focus_mode = Control.FOCUS_ALL
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_theme_font_override("font",DuskrootTypography.CODEX)
		add_theme_font_size_override("font_size",DuskrootTypography.CODEX_SIZE)
		mouse_entered.connect(func() -> void: if is_visible_in_tree(): grab_focus())
		focus_entered.connect(_restyle)
		focus_exited.connect(_restyle)
		pressed.connect(func() -> void:
			var audio := AudioDirector.of(self)
			if audio!=null: audio.play(&"sfx_ui_click"))
		_restyle()

	func set_marked(value: bool) -> void:
		marked = value
		_restyle()

	func set_indent(value: int) -> void:
		indent = value
		_restyle()

	func set_tail(value: String) -> void:
		tail = value
		queue_redraw()

	func _restyle() -> void:
		var ground := StyleBoxFlat.new()
		ground.bg_color = CodexPage.ROW_MARK if marked else Color(0,0,0,0)
		ground.content_margin_left = indent+(TEXT_LEFT if mark.a>0.0 else PLAIN_LEFT)
		ground.anti_aliasing = false
		for style: String in ["normal","hover","pressed","focus","hover_pressed"]:
			add_theme_stylebox_override(style,ground)
		var colour := CodexPage.INK_RED if has_focus() else (CodexPage.INK_DARK if marked else CodexPage.INK)
		for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
			add_theme_color_override(key,colour)
		queue_redraw()

	func _draw() -> void:
		var middle := floori(size.y*0.5)
		if mark.a>0.0:
			draw_rect(Rect2(indent+SWATCH_LEFT,middle-(SWATCH>>1),SWATCH,SWATCH),CodexPage.INK_DARK)
			draw_rect(Rect2(indent+SWATCH_LEFT+1,middle-(SWATCH>>1)+1,SWATCH-2,SWATCH-2),mark)
		if tail!="":
			var font := get_theme_font("font")
			var font_size := get_theme_font_size("font_size")
			var width := font.get_string_size(tail,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
			var right := size.x-POINTER_RIGHT-POINTER_REACH-TAIL_GAP
			draw_string(font,Vector2(right-width,floorf((size.y-font.get_height(font_size))*0.5+font.get_ascent(font_size))),tail,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,CodexPage.INK_DIM)
		if not marked: return
		# A small pointer to the left, at the row's right end.
		var tip := floori(size.x)-POINTER_RIGHT-POINTER_REACH
		for step in range(POINTER_REACH+1):
			draw_rect(Rect2(tip+step,middle-step,1,step*2+1),CodexPage.INK_RED)
