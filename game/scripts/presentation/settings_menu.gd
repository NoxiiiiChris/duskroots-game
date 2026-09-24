class_name SettingsMenu
extends Node
## Settings screen inside the existing menu panel (same Theme, styles and
## UiScale). Edits only the Draft of DuskrootSettings; Apply/Cancel/Defaults
## are explicit, dirty state and errors are visible, display changes show
## the timed confirmation, and key capture is modal: it ignores the event
## that opened it, repeats and releases, and Escape cancels it.

const ERROR_COLOR := Color("ffb49a")
const NOTE_COLOR := Color("c9ceb5")
const ACCENT := Color("e1c682")

var app: Node
var settings: DuskrootSettings
var category := "controls"
var open := false
var capturing := {}
var status_text := ""
var _countdown: Label

func configure(owner_app: Node, state: DuskrootSettings) -> void:
	app = owner_app
	settings = state
	name = "SettingsMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings.confirmation_changed.connect(_on_confirmation)

func is_open() -> bool:
	return open

func is_capturing() -> bool:
	return not capturing.is_empty()

func show_settings(which: String = "") -> void:
	open = true
	if which!="": category = which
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

func _clear() -> void:
	for child in app.menu_items.get_children():
		app.menu_items.remove_child(child)
		child.queue_free()

func _button(text: String, callback: Callable, parent: Node, size := 18) -> Button:
	var button: Button = app.menu_button(text,callback)
	app.menu_items.remove_child(button)
	button.add_theme_font_size_override("font_size",size)
	button.custom_minimum_size.y = 40
	parent.add_child(button)
	return button

func _row(parent: Node = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	(parent if parent!=null else app.menu_items).add_child(row)
	return row

func _name_label(text: String, parent: Node) -> Label:
	var name_label: Label = app.label(text,17)
	name_label.custom_minimum_size.x = 150
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(name_label)
	return name_label

func _rebuild() -> void:
	if not open: return
	_clear()
	_countdown = null
	if settings.confirming:
		_build_confirmation()
		app.request_pixel_ui_layout()
		return
	app.menu_items.add_child(app.label("SETTINGS",20,ACCENT))
	var tabs := _row()
	var focus_target: Button = null
	for which: String in SettingsSchema.CATEGORIES:
		var tab := _button(which.capitalize(),show_settings.bind(which),tabs)
		tab.name = "Tab_"+which
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.disabled = which==category
		if which==category: tab.add_theme_color_override("font_disabled_color",Color("213d36"))
		if focus_target==null and which!=category: focus_target = tab
	for notice: String in settings.notices:
		app.menu_items.add_child(app.label(notice,15,ERROR_COLOR))
	match category:
		"controls": _build_controls()
		"graphics": _build_graphics()
		"audio": _build_audio()
	if status_text!="":
		var status: Label = app.label(status_text,16,ERROR_COLOR if settings.last_error!="" else NOTE_COLOR)
		status.name = "SettingsStatus"
		app.menu_items.add_child(status)
	if settings.dirty():
		var pending: Label = app.label("Unapplied changes",16,ACCENT)
		pending.name = "DirtyNotice"
		app.menu_items.add_child(pending)
	var footer := _row()
	var apply := _button("Apply",_apply,footer)
	apply.name = "Apply"
	apply.disabled = not settings.dirty()
	var cancel := _button("Back",back,footer)
	cancel.name = "Back"
	var defaults := _button("Defaults",_defaults,footer)
	defaults.name = "Defaults"
	for button: Button in [apply,cancel,defaults]: button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(focus_target if focus_target!=null else cancel).grab_focus()
	app.request_pixel_ui_layout()

func _build_controls() -> void:
	for action: String in SettingsSchema.REBINDABLE:
		var id := "controls/"+action
		var row := _row()
		row.name = "Bind_"+action
		_name_label(SettingsSchema.ACTION_LABELS[action],row)
		var slots: Array = settings.draft_value(id)
		for slot in range(SettingsSchema.SLOTS):
			var text := SettingsSchema.input_label(slots[slot])
			if capturing.get("id","")==id and capturing.get("slot",-1)==slot: text = "Press…"
			var button := _button(text,_start_capture.bind(id,slot),row,16)
			button.name = "Slot%d" % slot
			button.custom_minimum_size.x = 118
		var reset := _button("↺",_reset_action.bind(id),row,16)
		reset.tooltip_text = "Default for this action"
		reset.custom_minimum_size.x = 40
	if is_capturing():
		app.menu_items.add_child(app.label("Press a key or mouse button. Escape cancels.",15,ACCENT))
	_slider("controls/stick_deadzone",0.05,0.6,0.01,func(v: float) -> String: return "%d%%" % roundi(v*100.0))
	app.menu_items.add_child(app.label("Controller: stick/d-pad move · A jump · X interact · Y sit · RB run · Start menu. Attack stays on the mouse.",14,NOTE_COLOR))

func _build_graphics() -> void:
	if not DisplaySettingsAdapter.has_display():
		app.menu_items.add_child(app.label("No display attached: window options are stored but not applied.",15,NOTE_COLOR))
	var mode := _option("graphics/window_mode",["Windowed","Fullscreen","Exclusive fullscreen"])
	mode.name = "WindowMode"
	var size := _option("graphics/window_size",SettingsSchema.WINDOW_SIZES)
	size.name = "WindowSize"
	size.disabled = settings.draft_value("graphics/window_mode")!="windowed"
	var screens := DisplaySettingsAdapter.screen_count()
	var monitor_row := _row()
	_name_label("Monitor",monitor_row)
	var monitor := OptionButton.new()
	monitor.name = "Monitor"
	for index in range(screens): monitor.add_item("Monitor %d" % (index+1),index)
	monitor.select(clampi(int(settings.draft_value("graphics/monitor")),0,screens-1))
	monitor.disabled = screens<2
	monitor.item_selected.connect(func(index: int) -> void: _edit("graphics/monitor",index))
	_style_option(monitor)
	monitor_row.add_child(monitor)
	_toggle("graphics/vsync").name = "VSync"
	var caps := []
	for cap: int in SettingsSchema.FPS_CAPS: caps.append("Unlimited" if cap==0 else "%d FPS" % cap)
	_option("graphics/fps_cap",caps).name = "FpsCap"
	app.menu_items.add_child(app.label("Display changes must be confirmed within %d seconds or they revert." % int(DuskrootSettings.CONFIRM_SECONDS),14,NOTE_COLOR))

func _build_audio() -> void:
	_slider("audio/master_volume",0.0,1.0,0.01,func(v: float) -> String: return "%d%%" % roundi(v*100.0))
	_toggle("audio/master_mute").name = "Mute"
	app.menu_items.add_child(app.label("Duskroot plays no sounds yet; this volume will apply to all of them.",14,NOTE_COLOR))

func _option(id: String, labels: Array) -> OptionButton:
	var entry := SettingsSchema.definition(id)
	var row := _row()
	_name_label(entry.label,row)
	var option := OptionButton.new()
	for index in range(labels.size()): option.add_item(str(labels[index]),index)
	option.select(maxi(0,entry.options.find(settings.draft_value(id))))
	option.item_selected.connect(func(index: int) -> void: _edit(id,entry.options[index]))
	_style_option(option)
	row.add_child(option)
	return option

func _style_option(option: OptionButton) -> void:
	option.custom_minimum_size = Vector2(240,40)
	option.add_theme_font_size_override("font_size",16)
	option.add_theme_color_override("font_color",Color("213d36"))
	option.add_theme_color_override("font_focus_color",Color("213d36"))
	option.add_theme_color_override("font_hover_color",Color("213d36"))
	option.add_theme_color_override("font_disabled_color",Color(0.13,0.24,0.21,0.5))
	for style_name: String in ["normal","hover","focus","disabled","pressed"]:
		var style: StyleBoxFlat = app.panel_style(Color("e4d2a0") if style_name!="focus" else Color("b9cead"))
		if style_name=="disabled": style.bg_color = Color("8f846a")
		style.content_margin_left = 10
		option.add_theme_stylebox_override(style_name,style)

func _toggle(id: String) -> CheckButton:
	var row := _row()
	_name_label(SettingsSchema.definition(id).label,row)
	var toggle := CheckButton.new()
	toggle.button_pressed = bool(settings.draft_value(id))
	toggle.toggled.connect(func(on: bool) -> void: _edit(id,on))
	row.add_child(toggle)
	return toggle

func _slider(id: String, low: float, high: float, step: float, format: Callable) -> HSlider:
	var row := _row()
	_name_label(SettingsSchema.definition(id).label,row)
	var slider := HSlider.new()
	slider.name = id.get_file().to_pascal_case()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = float(settings.draft_value(id))
	slider.custom_minimum_size = Vector2(200,40)
	var readout: Label = app.label(format.call(slider.value),16)
	readout.custom_minimum_size.x = 56
	slider.value_changed.connect(func(v: float) -> void:
		readout.text = format.call(v)
		if settings.set_draft(id,v): _refresh_footer())
	row.add_child(slider)
	row.add_child(readout)
	return slider

func _edit(id: String, new_value: Variant) -> void:
	status_text = ""
	settings.last_error = ""
	if settings.set_draft(id,new_value): _rebuild()

## Sliders rebuild only the footer state so dragging keeps focus.
func _refresh_footer() -> void:
	var apply := app.menu_items.find_child("Apply",true,false) as Button
	if apply!=null: apply.disabled = not settings.dirty()

func _reset_action(id: String) -> void:
	settings.reset_action(id)
	_rebuild()

func _defaults() -> void:
	settings.reset_draft(category)
	status_text = "%s defaults loaded. Apply to use them." % category.capitalize()
	_rebuild()

func _apply() -> void:
	var result := settings.apply_draft()
	if result.confirm and result.ok:
		status_text = ""
	elif result.ok:
		status_text = "Settings applied and saved."
	else:
		status_text = str(result.error)
	_rebuild()

func _build_confirmation() -> void:
	app.menu_items.add_child(app.label("KEEP THESE DISPLAY SETTINGS?",20,ACCENT))
	_countdown = app.label("",18)
	_countdown.name = "Countdown"
	app.menu_items.add_child(_countdown)
	_on_confirmation(settings.seconds_left())
	var keep: Button = app.menu_button("Keep",_confirm)
	keep.name = "Keep"
	app.menu_button("Revert",settings.revert_pending).name = "Revert"
	keep.grab_focus()

func _confirm() -> void:
	var result := settings.confirm_pending()
	status_text = "Settings applied and saved." if result.ok else str(result.error)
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
	_countdown.text = "Reverting in %d seconds." % ceili(left)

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
			status_text = "That input is reserved and cannot be bound."
			_rebuild()
		return
	var id: String = capturing.id
	var slot: int = capturing.slot
	capturing = {}
	var others := SettingsSchema.conflicts(settings.draft,input,id)
	if settings.bind_draft(id,slot,input):
		status_text = "" if others.is_empty() else "Swapped with %s." % SettingsSchema.ACTION_LABELS[others[0].get_file()]
	else:
		status_text = "Cannot bind that: another action would have no input left."
	_rebuild()
