class_name MenuRow
extends HBoxContainer
## A row of floating entries in the title's ornament (user 2026-10-15, after
## the ChatGPT mockup): a small diamond between two entries and under every
## entry a fine line with a diamond in its middle; the focused entry's line
## and diamond are gold and its diamond larger (the entry itself shows its
## gold, gem and glow, MenuEntry). The lines stand in UNDERLINE_ROOM below
## the entries, which reserve_underline() adds to the row's height.

const SEPARATION := 40
const UNDERLINE_ROOM := 10.0
## Canvas units between an entry's text and its line, the line's thickness
## and how far it runs past the text on both sides.
const LINE_GAP := 3.0
const LINE_WIDTH := 1.0
const LINE_REACH := 8.0
## Half the width of a diamond: under an entry, under the focused one, and
## between two entries.
const DIAMOND := 2.5
const DIAMOND_FOCUS := 4.5
const SEPARATOR := 3.5
const IDLE := Color(MenuStyle.BRONZE,0.6)
const FOCUS := MenuStyle.ACCENT

func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation",SEPARATION)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	child_entered_tree.connect(_on_child)

func _on_child(node: Node) -> void:
	var entry := node as MenuEntry
	if entry==null: return
	# The entries keep to the top; the room below holds their lines.
	entry.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	entry.focus_entered.connect(queue_redraw)
	entry.focus_exited.connect(queue_redraw)
	entry.resized.connect(queue_redraw)

## Makes room for the lines under the entries; call once they are added.
func reserve_underline() -> void:
	custom_minimum_size.y = 0.0
	custom_minimum_size.y = get_combined_minimum_size().y+UNDERLINE_ROOM

## The entries of the row in their order.
func entries() -> Array[MenuEntry]:
	var found: Array[MenuEntry] = []
	for child: Node in get_children():
		if child is MenuEntry and (child as Control).visible: found.append(child as MenuEntry)
	return found

## The entry that holds the focus, or null.
func focused() -> MenuEntry:
	for entry: MenuEntry in entries():
		if entry.has_focus() and not entry.disabled: return entry
	return null

## The width of an entry's text (canvas units).
static func text_width(entry: MenuEntry) -> float:
	return entry.get_theme_font("font").get_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,entry.get_theme_font_size("font_size")).x

func _draw() -> void:
	var row := entries()
	var lit := focused()
	for index in row.size():
		var entry := row[index]
		var width := text_width(entry)
		var y := entry.position.y+entry.size.y+LINE_GAP
		var left := entry.position.x-LINE_REACH
		var colour := FOCUS if entry==lit else IDLE
		draw_rect(Rect2(left,y,width+2.0*LINE_REACH,LINE_WIDTH),colour)
		_diamond(Vector2(entry.position.x+width*0.5,y+LINE_WIDTH*0.5),DIAMOND_FOCUS if entry==lit else DIAMOND,colour)
		if index+1<row.size():
			var next := row[index+1]
			var between := Vector2((entry.position.x+width+next.position.x)*0.5,entry.position.y+entry.size.y*0.5)
			_diamond(between,SEPARATOR,IDLE)

func _diamond(centre: Vector2, half: float, colour: Color) -> void:
	draw_colored_polygon(PackedVector2Array([centre+Vector2(0,-half),centre+Vector2(half,0),centre+Vector2(0,half),centre+Vector2(-half,0)]),colour)
