class_name TitleScreen
extends RefCounted
## The title and the credits as floating screens (split out of App in A4.95).
## Presentation only: every entry calls back into the app.

const LOGO_SIZE := Vector2(380,190)
const LOGO_GAP := 10
const ENTRY_GAP := 8
const ORNAMENT_WIDTH := 300

static func show(app: Node) -> void:
	var column: VBoxContainer = app.menu_screen(MenuLayout.COLUMN_WIDTH)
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
	var play: MenuEntry = app.menu_button(DuskrootLocale.t("MENU_PLAY"),app.show_worlds)
	play.name = "PlayButton"
	app.menu_button(DuskrootLocale.t("MENU_SETTINGS"),app.show_settings).name = "SettingsButton"
	app.menu_button(DuskrootLocale.t("MENU_CREDITS"),app.show_credits).name = "CreditsButton"
	app.menu_button(DuskrootLocale.t("MENU_QUIT"),app.quit_game).name = "QuitButton"
	MenuLayout.hints(app.menu_items,DuskrootLocale.t("HINT_MENU"))
	play.grab_focus()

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
	MenuLayout.hints(app.menu_items,DuskrootLocale.t("HINT_BACK"))
	app.request_pixel_ui_layout()

static func _gap(parent: Control, height: int) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
