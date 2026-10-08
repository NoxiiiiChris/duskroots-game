class_name PauseScreen
extends RefCounted
## The pause menu and its confirmations as floating screens over the darkened
## world (split out of App in A4.95; menu codex mockup v3: the ornament and
## its breathing spark, no book). Presentation only: every entry calls back
## into the app.

const ORNAMENT_WIDTH := 320
const COLUMN_SEPARATION := 6
const ENTRY_SEPARATION := 2
const ENTRY_GAP := 8

static func show(app: Node) -> void:
	var entries := _open(app,DuskrootLocale.t("PAUSE_HEADING"))
	var session: DuskrootSession = app.session
	var first := _entry(entries,"PAUSE_CONTINUE",app.resume,"ContinueButton")
	if session.save_enabled:
		_entry(entries,"PAUSE_SAVE",app._save_from_menu,"SaveButton")
		if session.saver!=null and session.saver.has_save():
			_entry(entries,"PAUSE_RELOAD",app.confirm_load,"ReloadButton")
	_entry(entries,"PAUSE_RESPAWN",app.restart,"RespawnButton")
	_entry(entries,"MENU_SETTINGS",app.show_settings,"SettingsButton")
	if session.save_failed:
		_entry(entries,"PAUSE_QUIT_UNSAVED",app.confirm_unsaved_quit,"QuitUnsaved")
	_entry(entries,"PAUSE_EXIT_SAVE" if session.save_enabled else "PAUSE_EXIT",app.exit_to_title,"ExitToTitle")
	_entry(entries,"PAUSE_QUIT_SAVE" if session.save_enabled else "MENU_QUIT",app.quit_game,"QuitButton")
	if session.save_status!="":
		var status := MenuStyle.note(session.save_status,MenuStyle.NOTE_SIZE,MenuStyle.DIM)
		status.name = "SaveStatus"
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		app.menu_target.add_child(status)
	MenuLayout.hints(app.menu_items,DuskrootLocale.t("HINT_PAUSE"))
	first.grab_focus()

static func confirm_reload(app: Node) -> void:
	var entries := _open(app,DuskrootLocale.t("RELOAD_HEADING"),DuskrootLocale.t("RELOAD_BODY"))
	_entry(entries,"RELOAD_CONFIRM",app.session.load_session,"ConfirmReload")
	_entry(entries,"COMMON_CANCEL",app.show_menu,"CancelReload").grab_focus()
	MenuLayout.hints(app.menu_items,DuskrootLocale.t("HINT_MENU"))
	app.request_pixel_ui_layout()

static func confirm_unsaved_quit(app: Node) -> void:
	var entries := _open(app,DuskrootLocale.t("QUIT_UNSAVED_HEADING"),DuskrootLocale.t("QUIT_UNSAVED_BODY"))
	_entry(entries,"QUIT_UNSAVED_CONFIRM",func() -> void: app.get_tree().quit(),"ConfirmQuitUnsaved")
	_entry(entries,"QUIT_UNSAVED_KEEP",app.show_menu,"KeepPlaying").grab_focus()
	MenuLayout.hints(app.menu_items,DuskrootLocale.t("HINT_MENU"))
	app.request_pixel_ui_layout()

## Title, ornament and an optional body line; returns the entry block (its
## entries start on one left edge, the block itself is centred).
static func _open(app: Node, title_text: String, body: String = "") -> VBoxContainer:
	var column: VBoxContainer = app.menu_screen()
	column.add_theme_constant_override("separation",COLUMN_SEPARATION)
	var title := MenuStyle.title(title_text)
	title.name = "PauseTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(MenuOrnament.new(ORNAMENT_WIDTH))
	if body!="":
		var note := MenuStyle.note(body,MenuStyle.SMALL_SIZE,MenuStyle.IDLE)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(note)
	var gap := Control.new()
	gap.custom_minimum_size.y = ENTRY_GAP
	column.add_child(gap)
	var entries := VBoxContainer.new()
	entries.name = "Entries"
	entries.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	entries.add_theme_constant_override("separation",ENTRY_SEPARATION)
	column.add_child(entries)
	return entries

static func _entry(parent: Control, key: String, callback: Callable, node_name: String) -> MenuEntry:
	var entry := MenuLayout.entry(parent,DuskrootLocale.t(key),callback,MenuStyle.SMALL_SIZE+1)
	entry.name = node_name
	return entry
