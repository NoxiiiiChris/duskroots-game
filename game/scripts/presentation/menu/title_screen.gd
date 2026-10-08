class_name TitleScreen
extends RefCounted
## The title and the credits as floating screens (split out of App in A4.95).
## Presentation only: every entry calls back into the app.

const LOGO_SIZE := Vector2(380,190)
const COLUMN_SEPARATION := 12
## Gap between the book and the title column, and the free edge round both.
const BOOK_GAP := 48
const CANVAS_MARGIN := Vector2(24,40)
const BOOK_SCALE_LARGE := 2
## The closed codex drifts slowly, as if it hangs in space.
const BOOK_FLOAT_PIXELS := 4.0
const BOOK_FLOAT_SECONDS := 3.0
const LOGO_GAP := 10
const ENTRY_GAP := 8
const ORNAMENT_WIDTH := 300

static func show(app: Node) -> void:
	MenuLayout.clear(app.menu_items)
	var holder := CenterContainer.new()
	holder.name = "TitleHolder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.menu_items.add_child(holder)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",BOOK_GAP)
	holder.add_child(row)
	# The closed codex floats beside the title; without its export the title
	# stands alone.
	var book := CodexBook.new()
	book.name = "TitleBook"
	if book.configure():
		book.pixel_scale = book_scale(app.menu.size,book.frame_size)
		book.mouse_filter = Control.MOUSE_FILTER_IGNORE
		book.focus_mode = Control.FOCUS_NONE
		var slot := Control.new()
		slot.name = "BookSlot"
		slot.custom_minimum_size = book.custom_minimum_size+Vector2(0,BOOK_FLOAT_PIXELS)
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(slot)
		slot.add_child(book)
		MenuLayout.float_gently(book,BOOK_FLOAT_PIXELS,BOOK_FLOAT_SECONDS)
	else:
		book.free()
		book = null
	var column := VBoxContainer.new()
	column.name = "Column"
	column.custom_minimum_size.x = LOGO_SIZE.x
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation",COLUMN_SEPARATION)
	row.add_child(column)
	app.menu_target = column
	var logo := TextureRect.new()
	# App.layout_pixel_ui sizes the logo by this name on small canvases.
	logo.name = "TitleLogo"
	logo.texture = app.DUSKROOT_LOGO
	logo.custom_minimum_size = LOGO_SIZE
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(logo)
	_gap(column,LOGO_GAP)
	column.add_child(MenuOrnament.new(ORNAMENT_WIDTH))
	_gap(column,ENTRY_GAP)
	var play: MenuEntry = app.menu_button(DuskrootLocale.t("MENU_PLAY"),func() -> void: play_pressed(app,book))
	play.name = "PlayButton"
	app.menu_button(DuskrootLocale.t("MENU_SETTINGS"),app.show_settings).name = "SettingsButton"
	app.menu_button(DuskrootLocale.t("MENU_CREDITS"),app.show_credits).name = "CreditsButton"
	app.menu_button(DuskrootLocale.t("MENU_QUIT"),app.quit_game).name = "QuitButton"
	MenuLayout.hints(app.menu_items,HintLine.menu())
	play.grab_focus()

## Whole screen units per book pixel: the large book where it fits beside
## the title column.
static func book_scale(canvas: Vector2, frame: Vector2i) -> int:
	var large := Vector2(frame*BOOK_SCALE_LARGE)+Vector2(BOOK_GAP+LOGO_SIZE.x+2.0*CANVAS_MARGIN.x,2.0*CANVAS_MARGIN.y)
	return BOOK_SCALE_LARGE if canvas.x>=large.x and canvas.y>=large.y else 1

## Play: the codex opens, then the calm fade leads to the worlds. The entries
## rest while the book moves, so nothing is chosen twice.
static func play_pressed(app: Node, book: CodexBook) -> void:
	if book==null or not is_instance_valid(book) or not book.ready_to_show:
		app.show_worlds()
		return
	if book.current_clip()!=CodexBook.CLOSED: return
	for entry: Node in app.menu_target.get_children():
		if entry is MenuEntry: entry.disabled = true
	book.open(func() -> void: MenuLayout.fade_through(app.menu,app.show_worlds))

static func show_credits(app: Node) -> void:
	var column: VBoxContainer = app.menu_screen()
	var heading := MenuStyle.heading(DuskrootLocale.t("MENU_CREDITS"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	column.add_child(MenuOrnament.new(ORNAMENT_WIDTH))
	for line: Array in [["DUSKROOT",MenuStyle.TITLE_SIZE,MenuStyle.ACCENT],[DuskrootLocale.t("CREDITS_BODY"),MenuStyle.SMALL_SIZE,MenuStyle.IDLE]]:
		var note := MenuStyle.note(line[0],line[1],line[2])
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(note)
	_gap(column,ENTRY_GAP+4)
	app.menu_button(DuskrootLocale.t("COMMON_BACK"),app.show_menu).grab_focus()
	MenuLayout.hints(app.menu_items,HintLine.back())
	app.request_pixel_ui_layout()

static func _gap(parent: Control, height: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
