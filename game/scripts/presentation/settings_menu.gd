class_name SettingsMenu
extends Node
## Settings in the open codex (A4.95; pages built by SettingsPages). Edits
## only the Draft of DuskrootSettings; Apply/Back/Defaults are explicit, dirty
## state and errors are visible on the left page, display changes show the
## timed confirmation, and key capture is modal: it ignores the event that
## opened it, repeats and releases, and Escape cancels it. The title and the
## pause menu open the same screen.

var app: Node
var settings: DuskrootSettings
var category := "general"
## Group of the Controls category and the spread of its bindings shown
## (SettingsPages.sheet: 0 is the index beside the first rows).
var group := SettingsPages.GROUP_KEYS
var binding_page := 0
var open := false
var capturing := {}
var status_text := ""
var status_is_error := false
var book: CodexBook

func configure(owner_app: Node, state: DuskrootSettings) -> void:
	app = owner_app
	settings = state
	name = "SettingsMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings.confirmation_changed.connect(_on_confirmation)
	# A new language re-labels the open screen at once.
	settings.applied_changed.connect(func(ids: PackedStringArray) -> void:
		if open and "general/language" in ids: _refresh(CodexBook.Side.LEFT,"Back"))

func is_open() -> bool:
	return open

func is_capturing() -> bool:
	return not capturing.is_empty()

func _t(key: String) -> String:
	return DuskrootLocale.t(key)

## Opens the codex on the settings; without its export there is no screen.
func show_settings(which: String = "") -> void:
	if which!="": category = which
	binding_page = 0
	open = true
	book = CodexScreen.open(app,_left(),_right(),HintLine.settings(),CodexBook.Side.LEFT)
	if book!=null: return
	push_warning("SettingsMenu: the codex is missing; the settings cannot be shown.")
	settings.cancel_draft()
	close()
	app.show_menu()

func show_category(which: String) -> void:
	category = which
	# A category opens on its first group.
	var groups := SettingsPages.groups_of(which)
	if not groups.is_empty() and not group in groups: group = groups[0]
	binding_page = 0
	status_text = ""
	_refresh(CodexBook.Side.LEFT,"Tab_"+which)

func show_group(which: String) -> void:
	group = which
	binding_page = 0
	status_text = ""
	_refresh(CodexBook.Side.LEFT,"Group_"+which)

## Turns `direction` spreads of bindings on (back when negative).
func turn_page(direction: int) -> void:
	var target := clampi(binding_page+direction,0,SettingsPages.binding_pages(group)-1)
	if target==binding_page or not _usable() or not book.at_rest(): return
	binding_page = target
	book.set_content(CodexBook.Side.NEXT_LEFT,_left())
	var fresh := _right()
	book.set_content(CodexBook.Side.NEXT_RIGHT,fresh)
	var turner := "PageNext" if direction>0 and target<SettingsPages.binding_pages(group)-1 else ("PagePrev" if target>0 else "PageNext")
	fresh.remember_focus(fresh.find_child(turner,true,false) as Control)
	app.audio.play(&"sfx_ui_click")
	book.turn(direction>0,func() -> void: book.activate(CodexBook.Side.RIGHT))

## Escape / Back: leave capture first; on a later spread of bindings turn
## back to the index; then discard Draft edits and return.
func back() -> void:
	if is_capturing():
		_stop_capture()
		return
	if settings.confirming:
		settings.revert_pending()
		return
	if binding_page>0:
		turn_page(-binding_page)
		return
	settings.cancel_draft()
	CodexScreen.leave(app,book,func() -> void:
		close()
		app.show_menu())

func close() -> void:
	open = false
	capturing = {}
	status_text = ""
	book = null

func _say(text: String, error: bool) -> void:
	status_text = text
	status_is_error = error

func _usable() -> bool:
	return open and book!=null and is_instance_valid(book)

func _left() -> CodexPage:
	return SettingsPages.confirmation_left() if settings.confirming else SettingsPages.left(self)

func _right() -> CodexPage:
	return SettingsPages.confirmation_right(self) if settings.confirming else SettingsPages.right(self)

## Builds both pages anew; the focus goes to `widget` on the page `side`.
func _refresh(side: int, widget: String) -> void:
	if not _usable(): return
	book.set_process_input(not is_capturing())
	var pages := {CodexBook.Side.LEFT:_left(),CodexBook.Side.RIGHT:_right()}
	for where: int in pages: book.set_content(where,pages[where])
	if settings.confirming:
		side = CodexBook.Side.RIGHT
		_on_confirmation(settings.seconds_left())
	else:
		var target := (pages[side] as CodexPage).find_child(widget,true,false) as Control
		if target!=null and target.focus_mode!=Control.FOCUS_NONE: (pages[side] as CodexPage).remember_focus(target)
	if book.at_rest(): book.activate(side)

## Only the left page, so a bar that is being dragged keeps its hold.
func _refresh_left() -> void:
	if _usable(): book.set_content(CodexBook.Side.LEFT,_left())

# --- called by the pages ----------------------------------------------------

func edit(id: String, new_value: Variant, keep_focus: String = "") -> void:
	status_text = ""
	settings.last_error = ""
	if settings.set_draft(id,new_value): _refresh(CodexBook.Side.RIGHT,keep_focus)

## Several values in one step (a preset): all of them or none.
func edit_many(values: Dictionary, keep_focus: String = "") -> void:
	status_text = ""
	settings.last_error = ""
	for id: String in values:
		if SettingsSchema.validate(id,values[id])==null: return
	for id: String in values: settings.set_draft(id,values[id])
	_refresh(CodexBook.Side.RIGHT,keep_focus)

func slide(id: String, new_value: float) -> void:
	status_text = ""
	if settings.set_draft(id,new_value): _refresh_left()

func reset_action(id: String, keep_focus: String) -> void:
	settings.reset_action(id)
	_say(_t("SET_ACTION_RESET") % _t(SettingsSchema.ACTION_LABELS[id.get_file()]),false)
	_refresh(CodexBook.Side.RIGHT,keep_focus)

func defaults() -> void:
	settings.reset_draft(category)
	_say(_t("SET_DEFAULTS_LOADED"),false)
	_refresh(CodexBook.Side.LEFT,"Defaults")

func apply() -> void:
	var result := settings.apply_draft()
	if result.confirm and result.ok:
		status_text = ""
	elif result.ok:
		_say(_t("SET_SAVED"),false)
	else:
		_say(str(result.error),true)
	_refresh(CodexBook.Side.LEFT,"Back")

func confirm() -> void:
	var result := settings.confirm_pending()
	if result.ok: _say(_t("SET_SAVED"),false)
	else: _say(str(result.error),true)
	_refresh(CodexBook.Side.LEFT,"Back")

func _countdown() -> Label:
	var page := book.content(CodexBook.Side.RIGHT) if _usable() else null
	return page.find_child("Countdown",true,false) as Label if page!=null else null

func _on_confirmation(left: float) -> void:
	if not _usable(): return
	var countdown := _countdown()
	if left<0.0:
		# Resolved (kept, reverted or timed out): leave the confirmation view.
		if countdown!=null: _refresh(CodexBook.Side.LEFT,"Back")
		return
	if countdown==null:
		_refresh(CodexBook.Side.RIGHT,"Keep")
		return
	countdown.text = _t("SET_REVERTING") % ceili(left)

func start_capture(id: String, slot: int) -> void:
	# The click or key that opened capture is still being delivered; begin
	# listening on the next frame so it is never taken as the new binding.
	capturing = {"id":id,"slot":slot,"armed":false}
	_say(_t("SET_CAPTURE_HINT"),false)
	_refresh(CodexBook.Side.RIGHT,SettingsPages.slot_name(id.get_file(),slot))
	await get_tree().process_frame
	if capturing.get("id","")==id: capturing.armed = true

## Ends the capture; the focus returns to the slot that listened.
func _end_capture(id: String, slot: int) -> void:
	capturing = {}
	_refresh(CodexBook.Side.RIGHT,SettingsPages.slot_name(id.get_file(),slot))

func _stop_capture() -> void:
	status_text = ""
	_end_capture(capturing.get("id",""),capturing.get("slot",0))

func _input(event: InputEvent) -> void:
	if not open or not is_capturing(): return
	get_viewport().set_input_as_handled()
	if not capturing.get("armed",false): return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		_stop_capture()
		return
	var input := SettingsSchema.input_from_event(event)
	if input=="":
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed and not event.is_echo():
			_say(_t("SET_RESERVED"),true)
			_refresh_left()
		return
	var id: String = capturing.id
	var slot: int = capturing.slot
	var others := SettingsSchema.conflicts(settings.draft,input,id)
	if settings.bind_draft(id,slot,input):
		if others.is_empty(): status_text = ""
		else: _say(_t("SET_SWAPPED") % _t(SettingsSchema.ACTION_LABELS[others[0].get_file()]),false)
	else:
		_say(_t("SET_BIND_REFUSED"),true)
	_end_capture(id,slot)
