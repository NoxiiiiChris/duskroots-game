class_name TitleScreen
extends RefCounted
## The title and the credits as floating screens (split out of App in A4.95).
## Presentation only: every entry calls back into the app. The closed codex
## beside the title is sized by the book one sees (CodexScreen.physical_scale,
## user 2026-10-14); on Play the title column fades and the book glides to
## the middle while it opens.

const LOGO_SIZE := Vector2(380,190)
const COLUMN_SEPARATION := 12
## Gap between the book and the title column.
const BOOK_GAP := 48
## The closed codex drifts slowly, as if it hangs in space; Play stops the
## drift (kept on the book under FLOAT_META) before the book glides.
const BOOK_FLOAT_PIXELS := 4.0
const BOOK_FLOAT_SECONDS := 3.0
const FLOAT_META := &"title_float"
## On Play the title column fades out this fast.
const COLUMN_FADE_SECONDS := 0.3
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
		book.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var slot := Control.new()
		slot.name = "BookSlot"
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(slot)
		slot.add_child(book)
		fit_book(book,app)
		# A changed window sizes the still book anew.
		holder.resized.connect(func() -> void:
			if is_instance_valid(book) and book.current_clip()==CodexBook.CLOSED: fit_book(book,app))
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

## Sizes the closed book beside the title column (the column and the gap
## stand next to it) and lets its slot hold the book one sees; the frame's
## empty edge hangs over the slot. Its drift starts anew from there (a drift
## of the old place would carry it back there).
static func fit_book(book: CodexBook, app: Node) -> void:
	_stop_drift(book)
	var gui := CodexScreen.gui_scale(app)
	book.pixel_scale = float(CodexScreen.physical_scale(book,app.menu.size,gui,BOOK_GAP+LOGO_SIZE.x))/gui
	var slot := book.get_parent() as Control
	slot.custom_minimum_size = (Vector2(book.closed_box.size)*book.pixel_scale).ceil()+Vector2(0,BOOK_FLOAT_PIXELS)
	book.position = -Vector2(book.closed_box.position)*book.pixel_scale
	book.set_meta(FLOAT_META,MenuLayout.float_gently(book,BOOK_FLOAT_PIXELS,BOOK_FLOAT_SECONDS))

## Stops the book's drift, if it has one.
static func _stop_drift(book: CodexBook) -> void:
	var drift: Variant = book.get_meta(FLOAT_META) if book.has_meta(FLOAT_META) else null
	if drift is Tween: (drift as Tween).kill()

## Play: the title column fades and the codex glides to the middle of the
## screen while it opens (its drift stopped first), then the calm fade leads
## to the worlds. The entries rest while the book moves, so nothing is
## chosen twice.
static func play_pressed(app: Node, book: CodexBook) -> void:
	if book==null or not is_instance_valid(book) or not book.ready_to_show:
		app.show_worlds()
		return
	if book.current_clip()!=CodexBook.CLOSED: return
	for entry: Node in app.menu_target.get_children():
		if entry is MenuEntry: entry.disabled = true
	_stop_drift(book)
	var middle := CodexScreen.centred(book,app.menu.size,CodexScreen.gui_scale(app))
	# Out of the title's row, where it stands: the row's layout must not move it while it glides.
	book.reparent(app.menu_items)
	var glide := book.create_tween().set_parallel()
	glide.tween_property(book,"position",middle-(app.menu_items.global_position-app.menu.global_position),book.clip_seconds(CodexBook.OPEN)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_property(app.menu_target,"modulate:a",0.0,COLUMN_FADE_SECONDS)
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
