class_name TitleScreen
extends RefCounted
## The title and the credits as floating screens (split out of App in A4.95).
## Presentation only: every entry calls back into the app. The title stands
## on one axis (user 2026-10-15, layout "Stapel"): the logo on top, the closed
## codex in the middle, sized by the book one sees (CodexScreen.physical_scale)
## in what the logo and the row of entries below it leave, and the entries
## in one row. On Play the logo and the entries fade and the book glides to
## the middle while it opens.

## The logo stands this share of the canvas's height (the mockup of
## 2026-10-15), at least LOGO_LEAST canvas units, in the texture's aspect.
const LOGO_SHARE := 0.18
const LOGO_LEAST := 80.0
## Gaps of the stack (logo, book, entries) and between the entries of the row.
const STACK_GAP := 12
const ROW_GAP := 40
## The closed codex drifts slowly, as if it hangs in space; Play stops the
## drift (kept on the book under FLOAT_META) before the book glides.
const BOOK_FLOAT_PIXELS := 4.0
const BOOK_FLOAT_SECONDS := 3.0
const FLOAT_META := &"title_float"
## On Play the logo and the entries fade out this fast.
const COLUMN_FADE_SECONDS := 0.3
const ENTRY_GAP := 8
const ORNAMENT_WIDTH := 300

static func show(app: Node) -> void:
	MenuLayout.clear(app.menu_items)
	var holder := CenterContainer.new()
	holder.name = "TitleHolder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The stack stands in the codex's room: above the hint line.
	holder.offset_top = CodexScreen.CANVAS_MARGIN.y
	holder.offset_bottom = -CodexScreen.HINT_ROOM
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.menu_items.add_child(holder)
	var stack := VBoxContainer.new()
	stack.name = "TitleStack"
	stack.add_theme_constant_override("separation",STACK_GAP)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(stack)
	var logo := TextureRect.new()
	logo.name = "TitleLogo"
	logo.texture = app.DUSKROOT_LOGO
	logo.custom_minimum_size = logo_size(app.menu.size,app.DUSKROOT_LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(logo)
	# The closed codex floats in the middle; without its export the title
	# stands without it.
	var book := CodexBook.new()
	book.name = "TitleBook"
	var slot := Control.new()
	if book.configure():
		book.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.name = "BookSlot"
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(slot)
		slot.add_child(book)
	else:
		slot.free()
		book.free()
		book = null
	var row := HBoxContainer.new()
	row.name = "TitleEntries"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",ROW_GAP)
	stack.add_child(row)
	app.menu_target = row
	var play: MenuEntry = app.menu_button(DuskrootLocale.t("MENU_PLAY"),func() -> void: play_pressed(app,book))
	play.name = "PlayButton"
	app.menu_button(DuskrootLocale.t("MENU_SETTINGS"),app.show_settings).name = "SettingsButton"
	app.menu_button(DuskrootLocale.t("MENU_CREDITS"),app.show_credits).name = "CreditsButton"
	app.menu_button(DuskrootLocale.t("MENU_QUIT"),app.quit_game).name = "QuitButton"
	MenuLayout.hints(app.menu_items,HintLine.menu())
	if book!=null:
		fit_book(book,app)
		# A changed window sizes the still book anew.
		holder.resized.connect(func() -> void:
			if is_instance_valid(book) and book.current_clip()==CodexBook.CLOSED: fit_book(book,app))
	play.grab_focus()

## The logo's room on `canvas`: LOGO_SHARE of its height in the
## texture's aspect.
static func logo_size(canvas: Vector2, texture: Texture2D) -> Vector2:
	var height := roundf(maxf(LOGO_LEAST,canvas.y*LOGO_SHARE))
	var aspect := texture.get_width()/float(texture.get_height()) if texture!=null and texture.get_height()>0 else 1.0
	return Vector2(roundf(height*aspect),height)

## Canvas units the logo, the row of entries and the stack's gaps take
## beside the book's own height.
static func stacked(app: Node) -> float:
	var row := app.menu_items.find_child("TitleEntries",true,false) as Control
	var entries := row.get_combined_minimum_size().y if row!=null else 0.0
	return logo_size(app.menu.size,app.DUSKROOT_LOGO).y+entries+2.0*STACK_GAP+BOOK_FLOAT_PIXELS

## Sizes the closed book between the logo and the entries and lets its slot
## hold the book one sees; the frame's empty edge hangs over the slot. Its
## drift starts anew from there (a drift of the old place would carry it
## back there).
static func fit_book(book: CodexBook, app: Node) -> void:
	_stop_drift(book)
	var logo := app.menu_items.find_child("TitleLogo",true,false) as Control
	if logo!=null: logo.custom_minimum_size = logo_size(app.menu.size,app.DUSKROOT_LOGO)
	var gui := CodexScreen.gui_scale(app)
	book.pixel_scale = float(CodexScreen.physical_scale(book,app.menu.size,gui,stacked(app)))/gui
	var slot := book.get_parent() as Control
	slot.custom_minimum_size = (Vector2(book.closed_box.size)*book.pixel_scale).ceil()+Vector2(0,BOOK_FLOAT_PIXELS)
	book.position = -Vector2(book.closed_box.position)*book.pixel_scale
	book.set_meta(FLOAT_META,MenuLayout.float_gently(book,BOOK_FLOAT_PIXELS,BOOK_FLOAT_SECONDS))

## Stops the book's drift, if it has one.
static func _stop_drift(book: CodexBook) -> void:
	var drift: Variant = book.get_meta(FLOAT_META) if book.has_meta(FLOAT_META) else null
	if drift is Tween: (drift as Tween).kill()

## Play: the logo and the entries fade and the codex glides to the middle
## of the screen while it opens (its drift stopped first), then the calm fade
## leads to the worlds. The entries rest while the book moves, so nothing is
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
	var logo := app.menu_items.find_child("TitleLogo",true,false) as Control
	if logo!=null: glide.tween_property(logo,"modulate:a",0.0,COLUMN_FADE_SECONDS)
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
