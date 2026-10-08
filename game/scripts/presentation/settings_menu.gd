class_name SettingsMenu
extends Node
## Settings as a floating screen (menu redesign 2026-09-24). Edits only the
## Draft of DuskrootSettings; Apply/Back/Defaults are explicit, dirty state
## and errors are visible, display changes show the timed confirmation, and
## key capture is modal: it ignores the event that opened it, repeats and
## releases, and Escape cancels it.

const TAB_KEYS := {"general":"SET_TAB_GENERAL","controls":"SET_TAB_CONTROLS","graphics":"SET_TAB_GRAPHICS","audio":"SET_TAB_AUDIO"}
const WINDOW_MODE_KEYS := ["SET_MODE_WINDOWED","SET_MODE_FULLSCREEN","SET_MODE_EXCLUSIVE"]
const LANGUAGE_KEYS := ["SET_LANGUAGE_SYSTEM","SET_LANGUAGE_EN","SET_LANGUAGE_DE"]

var app: Node
var settings: DuskrootSettings
var category := "general"
var open := false
var capturing := {}
var status_text := ""
var status_is_error := false
var _countdown: Label
var _focus_name := ""

func configure(owner_app: Node, state: DuskrootSettings) -> void:
	app = owner_app
	settings = state
	name = "SettingsMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings.confirmation_changed.connect(_on_confirmation)
	# A new language re-labels the open screen at once.
	settings.applied_changed.connect(func(ids: PackedStringArray) -> void:
		if open and "general/language" in ids: _rebuild())

func is_open() -> bool:
	return open

func is_capturing() -> bool:
	return not capturing.is_empty()

func _t(key: String) -> String:
	return DuskrootLocale.t(key)

func show_settings(which: String = "") -> void:
	open = true
	if which!="":
		category = which
		_focus_name = "Tab_"+which
	_rebuild()

## Escape / Back: leave capture first, then discard Draft edits and return.
func back() -> void:
	if is_capturing():
		_stop_capture()
		return
	if settings.confirming:
		settings.revert_pending()
		return
	settings.cancel_draft()
	close()
	app.show_menu()

func close() -> void:
	open = false
	capturing = {}
	status_text = ""

func _say(text: String, error: bool) -> void:
	status_text = text
	status_is_error = error

func _rebuild() -> void:
	if not open: return
	var remembered := _focus_name
	var focused := app.get_viewport().gui_get_focus_owner()
	if remembered=="" and focused!=null and app.menu_items.is_ancestor_of(focused): remembered = str(app.menu_items.get_path_to(focused))
	_focus_name = ""
	MenuLayout.clear(app.menu_items)
	_countdown = null
	if settings.confirming:
		_build_confirmation()
		app.request_pixel_ui_layout()
		return
	var column := MenuLayout.column(app.menu_items,680,10,34)
	var heading := MenuStyle.heading(_t("SET_HEADING"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var tabs := MenuLayout.row(column,40)
	for which: String in SettingsSchema.CATEGORIES:
		var tab := MenuLayout.entry(tabs,_t(TAB_KEYS[which]),show_settings.bind(which),MenuStyle.SMALL_SIZE+2)
		tab.name = "Tab_"+which
		if which==category: tab.tint(MenuStyle.ACCENT.darkened(0.1),MenuStyle.ACCENT)
	for notice: String in settings.notices:
		column.add_child(MenuStyle.note(notice,MenuStyle.NOTE_SIZE,MenuStyle.ERROR))
	# The category body scrolls without any panel when it is long.
	var scroll := ScrollContainer.new()
	scroll.name = "Body"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(680,maxf(200.0,app.menu.size.y-250.0))
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",6)
	scroll.add_child(body)
	match category:
		"general": _build_general(body)
		"controls": _build_controls(body)
		"graphics": _build_graphics(body)
		"audio": _build_audio(body)
	# Only as tall as its content; long lists scroll within the free space.
	scroll.custom_minimum_size.y = clampf(body.get_combined_minimum_size().y+4.0,60.0,maxf(200.0,app.menu.size.y-250.0))
	if status_text!="":
		var status := MenuStyle.note(status_text,MenuStyle.NOTE_SIZE+1,MenuStyle.ERROR if status_is_error else MenuStyle.IDLE)
		status.name = "SettingsStatus"
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(status)
	if settings.dirty():
		var pending := MenuStyle.note(_t("SET_DIRTY"),MenuStyle.NOTE_SIZE+1,MenuStyle.ACCENT)
		pending.name = "DirtyNotice"
		pending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(pending)
	var footer := MenuLayout.row(column,48)
	var apply := MenuLayout.entry(footer,_t("SET_APPLY"),_apply)
	apply.name = "Apply"
	apply.disabled = not settings.dirty()
	MenuLayout.entry(footer,_t("COMMON_BACK"),back).name = "Back"
	MenuLayout.entry(footer,_t("SET_DEFAULTS"),_defaults).name = "Defaults"
	MenuLayout.hints(app.menu_items,HintLine.settings())
	# Focus comes back to the same control: by path, else by name.
	var target: Control = null
	if remembered!="":
		target = app.menu_items.get_node_or_null(NodePath(remembered)) as Control
		if target==null: target = app.menu_items.find_child(remembered,true,false) as Control
	if target==null or target.focus_mode==Control.FOCUS_NONE or (target is BaseButton and target.disabled):
		target = app.menu_items.find_child("Tab_"+category,true,false) as Control
	target.grab_focus()
	app.request_pixel_ui_layout()

func _build_general(body: VBoxContainer) -> void:
	var languages := []
	for key: String in LANGUAGE_KEYS: languages.append(_t(key))
	_option(body,"general/language",languages).name = "Language"
	var note := MenuStyle.note(_t("SET_LANGUAGE_NOTE"),MenuStyle.NOTE_SIZE,MenuStyle.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)

func _build_controls(body: VBoxContainer) -> void:
	for action: String in SettingsSchema.REBINDABLE:
		var id := "controls/"+action
		var line := MenuLayout.setting_row(body,_t(SettingsSchema.ACTION_LABELS[action]))
		line.name = "Bind_"+action
		var slots: Array = settings.draft_value(id)
		for slot in range(SettingsSchema.SLOTS):
			var input: String = slots[slot]
			var listening: bool = capturing.get("id","")==id and capturing.get("slot",-1)==slot
			# The input's icon; the text label for an empty slot, while capturing or without an icon.
			var icon: Texture2D = null if listening else InputIcons.texture(input)
			var text := "" if icon!=null else (_t("SET_PRESS") if listening else SettingsSchema.input_label(input))
			var button := MenuLayout.entry(line,text,_start_capture.bind(id,slot),MenuStyle.SMALL_SIZE)
			button.name = "Slot%d" % slot
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.custom_minimum_size.x = 150
			if icon!=null: _show_icon(button,input,icon)
		var reset := MenuLayout.entry(line,_t("SET_RESET"),_reset_action.bind(id),MenuStyle.NOTE_SIZE+1)
		reset.name = "Reset"
		reset.tooltip_text = _t("SET_RESET_TIP")
	if is_capturing():
		body.add_child(MenuStyle.note(_t("SET_CAPTURE_HINT"),MenuStyle.NOTE_SIZE,MenuStyle.ACCENT))
	_slider(body,"controls/stick_deadzone",0.05,0.6,0.01,func(v: float) -> String: return "%d%%" % roundi(v*100.0))
	var pad := MenuStyle.note(_t("SET_CONTROLLER_NOTE"),MenuStyle.NOTE_SIZE,MenuStyle.DIM)
	pad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(pad)

## A binding slot shows its input's icon, centred; the focus variant while it
## has the focus (hover takes the focus too).
func _show_icon(button: MenuEntry, input: String, normal: Texture2D) -> void:
	var focused := InputIcons.texture(input,InputIcons.STYLE_RUNE_STONE,InputIcons.VARIANT_FOCUS)
	if focused==null: focused = normal
	button.icon = normal
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_entered.connect(func() -> void: button.icon = focused)
	button.focus_exited.connect(func() -> void: button.icon = normal)

func _build_graphics(body: VBoxContainer) -> void:
	if not DisplaySettingsAdapter.has_display():
		body.add_child(MenuStyle.note(_t("SET_NO_DISPLAY"),MenuStyle.NOTE_SIZE,MenuStyle.DIM))
	var modes := []
	for key: String in WINDOW_MODE_KEYS: modes.append(_t(key))
	_option(body,"graphics/window_mode",modes).name = "WindowMode"
	var size := _option(body,"graphics/window_size",SettingsSchema.WINDOW_SIZES)
	size.name = "WindowSize"
	size.disabled = settings.draft_value("graphics/window_mode")!="windowed"
	var screens := DisplaySettingsAdapter.screen_count()
	var monitors := []
	for index in range(screens): monitors.append(_t("SET_MONITOR_N") % (index+1))
	var monitor_row := MenuLayout.setting_row(body,_t("SET_MONITOR"))
	var monitor := MenuOption.new(monitors,clampi(int(settings.draft_value("graphics/monitor")),0,screens-1))
	monitor.name = "Monitor"
	monitor.disabled = screens<2
	monitor.value_changed.connect(func(index: int) -> void: _edit("graphics/monitor",index,"Monitor"))
	monitor_row.add_child(monitor)
	_toggle(body,"graphics/vsync").name = "VSync"
	var caps := []
	for cap: int in SettingsSchema.FPS_CAPS: caps.append(_t("SET_FPS_UNLIMITED") if cap==0 else _t("SET_FPS_N") % cap)
	_option(body,"graphics/fps_cap",caps).name = "FpsCap"
	var note := MenuStyle.note(_t("SET_CONFIRM_NOTE") % int(DuskrootSettings.CONFIRM_SECONDS),MenuStyle.NOTE_SIZE,MenuStyle.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)

func _build_audio(body: VBoxContainer) -> void:
	for id: String in AudioSettingsAdapter.VOLUME_BUSES:
		_slider(body,id,0.0,1.0,0.01,func(v: float) -> String: return "%d%%" % roundi(v*100.0))
	_toggle(body,"audio/master_mute").name = "Mute"
	var note := MenuStyle.note(_t("SET_AUDIO_NOTE"),MenuStyle.NOTE_SIZE,MenuStyle.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)

func _option(body: VBoxContainer, id: String, labels: Array) -> MenuOption:
	var entry := SettingsSchema.definition(id)
	var line := MenuLayout.setting_row(body,_t(entry.label))
	var option := MenuOption.new(labels,maxi(0,entry.options.find(settings.draft_value(id))))
	option.value_changed.connect(func(index: int) -> void: _edit(id,entry.options[index],option.name))
	line.add_child(option)
	return option

func _toggle(body: VBoxContainer, id: String) -> MenuOption:
	var line := MenuLayout.setting_row(body,_t(SettingsSchema.definition(id).label))
	var toggle := MenuOption.new([_t("SET_OFF"),_t("SET_ON")],1 if bool(settings.draft_value(id)) else 0)
	toggle.value_changed.connect(func(index: int) -> void: _edit(id,index==1,toggle.name))
	line.add_child(toggle)
	return toggle

func _slider(body: VBoxContainer, id: String, low: float, high: float, step: float, format: Callable) -> HSlider:
	var line := MenuLayout.setting_row(body,_t(SettingsSchema.definition(id).label))
	var slide := MenuStyle.slider(float(settings.draft_value(id)),low,high,step)
	slide.name = id.get_file().to_pascal_case()
	var readout := MenuStyle.note(format.call(slide.value),MenuStyle.SMALL_SIZE,MenuStyle.IDLE)
	readout.custom_minimum_size.x = 56
	slide.value_changed.connect(func(v: float) -> void:
		readout.text = format.call(v)
		if settings.set_draft(id,v): _refresh_footer())
	line.add_child(slide)
	line.add_child(readout)
	return slide

func _edit(id: String, new_value: Variant, keep_focus: String = "") -> void:
	status_text = ""
	settings.last_error = ""
	if settings.set_draft(id,new_value):
		_focus_name = keep_focus
		_rebuild()

## Sliders only refresh the footer so dragging keeps focus.
func _refresh_footer() -> void:
	var apply := app.menu_items.find_child("Apply",true,false) as Button
	if apply!=null: apply.disabled = not settings.dirty()

func _reset_action(id: String) -> void:
	settings.reset_action(id)
	_rebuild()

func _defaults() -> void:
	settings.reset_draft(category)
	_say(_t("SET_DEFAULTS_LOADED"),false)
	_focus_name = "Defaults"
	_rebuild()

func _apply() -> void:
	var result := settings.apply_draft()
	if result.confirm and result.ok:
		status_text = ""
	elif result.ok:
		_say(_t("SET_SAVED"),false)
	else:
		_say(str(result.error),true)
	_focus_name = "Back"
	_rebuild()

func _build_confirmation() -> void:
	var column := MenuLayout.column(app.menu_items,460,12)
	var heading := MenuStyle.heading(_t("SET_KEEP_HEADING"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_countdown = MenuStyle.note("",MenuStyle.SMALL_SIZE+2,MenuStyle.ACCENT)
	_countdown.name = "Countdown"
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_countdown)
	_on_confirmation(settings.seconds_left())
	var keep := MenuLayout.entry(column,_t("SET_KEEP"),_confirm)
	keep.name = "Keep"
	keep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var revert := MenuLayout.entry(column,_t("SET_REVERT"),settings.revert_pending)
	revert.name = "Revert"
	revert.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	MenuLayout.hints(app.menu_items,HintLine.menu())
	keep.grab_focus()

func _confirm() -> void:
	var result := settings.confirm_pending()
	if result.ok: _say(_t("SET_SAVED"),false)
	else: _say(str(result.error),true)
	_rebuild()

func _on_confirmation(left: float) -> void:
	if not open: return
	if left<0.0:
		# Resolved (kept, reverted or timed out): leave the confirmation view.
		if _countdown!=null: _rebuild()
		return
	if _countdown==null:
		_rebuild()
		return
	_countdown.text = _t("SET_REVERTING") % ceili(left)

func _start_capture(id: String, slot: int) -> void:
	status_text = ""
	# The click or key that opened capture is still being delivered; begin
	# listening on the next frame so it is never taken as the new binding.
	capturing = {"id":id,"slot":slot,"armed":false}
	_rebuild()
	await get_tree().process_frame
	if capturing.get("id","")==id: capturing.armed = true

func _stop_capture() -> void:
	capturing = {}
	_rebuild()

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
			_rebuild()
		return
	var id: String = capturing.id
	var slot: int = capturing.slot
	capturing = {}
	var others := SettingsSchema.conflicts(settings.draft,input,id)
	if settings.bind_draft(id,slot,input):
		if others.is_empty(): status_text = ""
		else: _say(_t("SET_SWAPPED") % _t(SettingsSchema.ACTION_LABELS[others[0].get_file()]),false)
	else:
		_say(_t("SET_BIND_REFUSED"),true)
	_rebuild()
