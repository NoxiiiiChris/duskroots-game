class_name MenuRow
extends HBoxContainer
## A row of floating entries in the title's ornament (user 2026-10-15, after
## the ChatGPT mockup; on the HUD grid in the Runenstein colours since
## 2026-10-25): a small diamond between two entries and under every entry a
## line with a diamond in its middle; the lit entry's line and diamond are
## rift-lit and its diamond larger (the entry itself and the menu's rune
## stone show the rest, MenuEntry and MenuMarker). The lines stand in
## UNDERLINE_ROOM below the entries, which reserve_underline() adds to the
## row's height; between two entries there is room for the rune stone.

const TEXEL := MenuStyle.TEXEL
## Canvas units between an entry's text box and its line; the line is one
## texel thick and runs LINE_REACH past the text on both sides.
const LINE_GAP := 2.0
const LINE_REACH := 8.0
## Reach of a diamond in texels from its centre: under an entry, under the
## lit one, and between two entries.
const DIAMOND := 1
const DIAMOND_FOCUS := 2
const SEPARATOR := 1
const UNDERLINE_ROOM := LINE_GAP+(DIAMOND_FOCUS+1)*TEXEL
## Canvas units the separator keeps clear of the rune stone on each side.
const MARKER_CLEARANCE := TEXEL
const SEPARATION := 2*(MenuMarker.REACH+(SEPARATOR+1)*TEXEL+MARKER_CLEARANCE)
const IDLE := Color(MenuStyle.ENTRY_IDLE,0.45)
const FOCUS := MenuStyle.RIFT
const FOCUS_CORE := MenuStyle.ENTRY_LIT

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

func _draw() -> void:
	var row := entries()
	var lit := focused()
	for index in row.size():
		var entry := row[index]
		var width := entry.text_width()
		var y := _snap(entry.position.y+entry.size.y+LINE_GAP)
		var left := _snap(entry.position.x-LINE_REACH)
		var colour := FOCUS if entry==lit else IDLE
		draw_rect(Rect2(left,y,_snap(entry.position.x+width+LINE_REACH)-left,TEXEL),colour)
		var middle := Vector2(_snap(entry.position.x+(width-TEXEL)*0.5),y)
		_diamond(middle,DIAMOND_FOCUS if entry==lit else DIAMOND,colour)
		if entry==lit: _diamond(middle,0,FOCUS_CORE)
		if index+1<row.size():
			var next := row[index+1]
			_diamond(Vector2(_snap((entry.position.x+width+next.position.x-TEXEL)*0.5),_snap(entry.position.y+(entry.size.y-TEXEL)*0.5)),SEPARATOR,IDLE)

static func _snap(value: float) -> float:
	return snappedf(value,TEXEL)

## A pixel diamond of whole texels; `centre` is its middle texel's corner.
func _diamond(centre: Vector2, reach: int, colour: Color) -> void:
	for dy in range(-reach,reach+1):
		var half := reach-absi(dy)
		draw_rect(Rect2(centre.x-half*TEXEL,centre.y+dy*TEXEL,(half*2+1)*TEXEL,TEXEL),colour)
