class_name TitleScreen
extends RefCounted
## The title and the credits as floating screens (split out of App in A4.95).
## Presentation only: every entry calls back into the app. The title stands
## on one axis (user 2026-10-15, layout "Stapel"): the logo on top, the closed
## codex in the middle, sized by the book one sees (CodexScreen.physical_scale)
## in what the logo and the row of entries below it leave, and the entries
## in one row. On Play the logo and the entries fade and the book glides to
## the middle while it opens.
##
## Round the book stands the title's scene (TitleScene, user 2026-10-15): the
## book rests oblique over an altar, among rune stones, islands and pillars;
## the scene bobs the book on the beat and lights it from below until Play.

## The logo stands this share of the canvas's height (the mockup of
## 2026-10-15), at least LOGO_LEAST canvas units, in the texture's aspect.
const LOGO_SHARE := 0.18
const LOGO_LEAST := 80.0
## The gap between the stack's parts (logo, book, entries).
const STACK_GAP := 12
## On Play the logo and the entries fade out this fast.
const COLUMN_FADE_SECONDS := 0.3
const ENTRY_GAP := 8
const ORNAMENT_WIDTH := 300

static func show(app: Node) -> void:
	MenuLayout.clear(app.menu_items)
	# The scene stands behind the stack; without its export the title stands without it.
	var scene := TitleScene.new()
	scene.name = "TitleScene"
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if scene.configure():
		app.menu_items.add_child(scene)
	else:
		scene.free()
		scene = null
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
		book.show_rest()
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
	# The row's diamonds and lines follow the ChatGPT mockup (user 2026-10-15).
	var row := MenuRow.new()
	row.name = "TitleEntries"
	stack.add_child(row)
	app.menu_target = row
	var play: MenuEntry = app.menu_button(DuskrootLocale.t("MENU_PLAY"),func() -> void: play_pressed(app,book))
	play.name = "PlayButton"
	app.menu_button(DuskrootLocale.t("MENU_SETTINGS"),app.show_settings).name = "SettingsButton"
	app.menu_button(DuskrootLocale.t("MENU_CREDITS"),app.show_credits).name = "CreditsButton"
	app.menu_button(DuskrootLocale.t("MENU_QUIT"),app.quit_game).name = "QuitButton"
	row.reserve_underline()
	MenuLayout.hints(app.menu_items,HintLine.menu())
	if book!=null:
		if scene!=null: scene.follow(book,slot)
		fit_book(book,app)
		# A changed window sizes the still book anew.
		holder.resized.connect(func() -> void:
			if is_instance_valid(book) and book.resting(): fit_book(book,app))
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
	return logo_size(app.menu.size,app.DUSKROOT_LOGO).y+entries+2.0*STACK_GAP

## The title's scene, or null when it stands without one.
static func scene_of(app: Node) -> TitleScene:
	return app.menu_items.find_child("TitleScene",false,false) as TitleScene

## Book pixels the resting book takes on the screen: its oblique rest and,
## with the scene, the altar below it.
static func resting_size(book: CodexBook, scene: TitleScene) -> Vector2i:
	return book.rest_box.size+Vector2i(0,scene.room_below() if scene!=null else 0)

## Sizes the resting book (and the altar below it) between the logo and the
## entries and lets its slot hold what one sees; the frame's empty edge
## hangs over the slot. The scene takes the same scale.
static func fit_book(book: CodexBook, app: Node) -> void:
	var logo := app.menu_items.find_child("TitleLogo",true,false) as Control
	if logo!=null: logo.custom_minimum_size = logo_size(app.menu.size,app.DUSKROOT_LOGO)
	var gui := CodexScreen.gui_scale(app)
	var scene := scene_of(app)
	var resting := resting_size(book,scene)
	book.pixel_scale = float(CodexScreen.physical_scale(book,app.menu.size,gui,stacked(app),resting))/gui
	var slot := book.get_parent() as Control
	slot.custom_minimum_size = (Vector2(resting)*book.pixel_scale).ceil()
	book.position = -Vector2(book.rest_box.position)*book.pixel_scale
	if scene!=null: scene.set_art_scale(book.pixel_scale,gui)

## Play: the logo and the entries fade and the codex leaves the scene (no
## more bob, no light from below), turns to the front and glides to the
## middle of the screen while it opens, then the calm fade leads to the
## worlds. The entries rest while the book moves, so nothing is chosen twice.
static func play_pressed(app: Node, book: CodexBook) -> void:
	if book==null or not is_instance_valid(book) or not book.ready_to_show:
		app.show_worlds()
		return
	if not book.resting(): return
	for entry: Node in app.menu_target.get_children():
		if entry is MenuEntry: entry.disabled = true
	var scene := scene_of(app)
	if scene!=null: scene.release()
	var middle := CodexScreen.centred(book,app.menu.size,CodexScreen.gui_scale(app))
	var seconds := book.opening_seconds()
	# Out of the title's row, where it stands: the row's layout must not move it while it glides.
	book.reparent(app.menu_items)
	var glide := book.create_tween().set_parallel()
	glide.tween_property(book,"position",middle-(app.menu_items.global_position-app.menu.global_position),seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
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
