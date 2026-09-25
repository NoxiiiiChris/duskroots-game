extends SceneTree
## Application shell, slices Settings core / real adapters / Settings UI:
## schema validation, versioned atomic store with field fallback and
## preservation of damaged or newer files, Default/Saved/Draft/Applied
## semantics, transactional apply with rollback, timed display confirmation
## (timeout and crash restart use the confirmed values), real InputMap and
## audio-bus application, and the settings screen in the real menu. Never
## touches world saves or the player's own settings file.

const DIR := "user://duskroot_settings_test"
var checks := 0
var failures := 0

class FakeAdapter:
	extends RefCounted
	var category: String
	var fail := false
	var seen: Array = []
	func _init(which: String) -> void: category = which
	func label() -> String: return category.capitalize()
	func ids() -> PackedStringArray: return SettingsSchema.ids(category)
	func apply(values: Dictionary) -> Error:
		seen.append(values.duplicate(true))
		return ERR_CANT_CREATE if fail else OK

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	_wipe()
	schema_checks()
	store_checks()
	await state_checks()
	adapter_checks()
	await ui_checks()
	_wipe()
	print("SETTINGS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _wipe() -> void:
	var dir := DirAccess.open(DIR)
	if dir==null:
		DirAccess.make_dir_recursive_absolute(DIR)
		return
	for folder: String in dir.get_directories():
		for file: String in DirAccess.get_files_at(DIR+"/"+folder): DirAccess.remove_absolute(DIR+"/"+folder+"/"+file)
		DirAccess.remove_absolute(DIR+"/"+folder)
	for file: String in dir.get_files(): DirAccess.remove_absolute(DIR+"/"+file)

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)

func schema_checks() -> void:
	var defaults := SettingsSchema.defaults()
	var clean: Array = SettingsSchema.sanitize(defaults)
	check(clean[1].is_empty() and clean[0]==defaults,"Defaults are valid and bindings are unique")
	for id: String in defaults: check(SettingsSchema.validate(id,defaults[id])!=null,"Default of %s validates" % id)
	check(SettingsSchema.validate("audio/master_volume",NAN)==null and SettingsSchema.validate("audio/master_volume",INF)==null,"Non-finite values are rejected")
	check(SettingsSchema.validate("audio/master_volume",1.5)==null and SettingsSchema.validate("audio/master_volume",-0.1)==null,"Out-of-range values are rejected")
	check(SettingsSchema.validate("audio/master_volume",1)==1.0 and SettingsSchema.validate("audio/master_volume","0.5")==null,"Integers are accepted for floats, strings are not")
	check(SettingsSchema.validate("graphics/window_mode","borderless-ish")==null and SettingsSchema.validate("graphics/fps_cap",75)==null,"Values outside the allowed list are rejected")
	check(SettingsSchema.validate("graphics/vsync",1)==null and SettingsSchema.validate("graphics/monitor",2.0)==null,"Wrong types are rejected")
	for broken: Variant in [["key:87"],["key:87","key:87"],["","" ],["key:-5",""],["pad:3",""],["key:%d" % KEY_ESCAPE,""],["mouse:%d" % MOUSE_BUTTON_LEFT,""],"key:87",["key:abc",""]]:
		check(SettingsSchema.validate("controls/move_up",broken)==null,"Malformed binding is rejected: %s" % str(broken))
	check(SettingsSchema.validate("controls/move_up",["key:%d" % KEY_I,""])==["key:%d" % KEY_I,""],"A one-slot binding is valid")
	check(SettingsSchema.validate("controls/unknown",true)==null and SettingsSchema.definition("controls/menu").is_empty(),"Unknown and non-rebindable settings do not exist")
	var raw := defaults.duplicate(true)
	raw["controls/move_down"] = ["key:%d" % KEY_W,""]
	var fixed: Array = SettingsSchema.sanitize(raw)
	check(fixed[0]["controls/move_down"]==SettingsSchema.default_binding("move_down") and fixed[0]["controls/move_up"]==defaults["controls/move_up"],"A colliding binding falls back to its default")
	check(SettingsSchema.input_label("key:%d" % KEY_W)!="" and SettingsSchema.input_label("mouse:%d" % MOUSE_BUTTON_RIGHT)=="Right mouse","Bindings have readable labels")

func store_checks() -> void:
	var path := DIR+"/settings.cfg"
	var store := SettingsStore.new(path)
	check(store.load_values()==SettingsSchema.defaults() and store.status=="missing","A missing file gives defaults")
	var values := SettingsSchema.defaults()
	values["audio/master_volume"] = 0.35
	values["controls/jump"] = ["key:%d" % KEY_K,""]
	check(store.save_values(values)==OK and not FileAccess.file_exists(path+".tmp"),"Commit writes the file and leaves no temporary file")
	var again := SettingsStore.new(path)
	check(again.load_values()==values and again.status=="ok","Saved values round-trip exactly")
	# One bad field falls back; valid fields survive.
	_write(path,"[meta]\nversion=1\n[audio]\nmaster_volume=\"loud\"\nmaster_mute=true\n[graphics]\nvsync=false\nfps_cap=75\n[mystery]\nx=1\n")
	var mixed := again.load_values()
	check(again.status=="recovered" and mixed["audio/master_mute"]==true and mixed["graphics/vsync"]==false,"Valid fields survive next to invalid ones")
	check(mixed["audio/master_volume"]==0.8 and mixed["graphics/fps_cap"]==0 and again.issues.size()==3,"Invalid and unknown fields fall back and are reported")
	# A damaged file is kept, never parsed as success and never overwritten.
	var garbage := "[meta\nversion=1\n[audio\nmaster_volume=0.2\n"
	_write(path,garbage)
	var broken := SettingsStore.new(path)
	check(broken.load_values()==SettingsSchema.defaults() and broken.status=="unreadable" and not broken.issues.is_empty(),"A damaged file gives defaults and a visible notice")
	check(_read(path)==garbage,"Loading never rewrites a damaged file")
	check(broken.save_values(values)==OK and _preserved("unreadable")==garbage,"The damaged file is moved aside before the next commit")
	check(SettingsStore.new(path).load_values()==values,"The new commit is valid")
	# A newer version is preserved too.
	_write(path,"[meta]\nversion=99\n[audio]\nmaster_volume=0.1\n")
	var future := SettingsStore.new(path)
	check(future.load_values()==SettingsSchema.defaults() and future.status=="future_version","A newer settings version is not interpreted")
	check(future.save_values(values)==OK and _preserved("future_version").contains("version=99"),"The newer file is preserved before a commit")
	# Failed writes: the old file survives and the error is explicit.
	var good := _read(path)
	DirAccess.make_dir_absolute(path+".tmp")
	var blocked := SettingsStore.new(path)
	blocked.load_values()
	values["audio/master_volume"] = 0.6
	check(blocked.save_values(values)!=OK and _read(path)==good,"A failed write reports an error and keeps the last good file")
	DirAccess.remove_absolute(path+".tmp")
	_write(DIR+"/blocker","not a folder")
	check(SettingsStore.new(DIR+"/blocker/settings.cfg").save_values(values)!=OK,"An unwritable location reports an error")
	var invalid := values.duplicate(true)
	invalid["audio/master_volume"] = 9.0
	check(SettingsStore.new(path).save_values(invalid)==ERR_INVALID_DATA and _read(path)==good,"Invalid values are never written")

func _preserved(kind: String) -> String:
	for file: String in DirAccess.get_files_at(DIR):
		if file.begins_with("settings.cfg."+kind+"-"):
			var text := _read(DIR+"/"+file)
			DirAccess.remove_absolute(DIR+"/"+file)
			return text
	return ""

func _state(path: String, adapters: Array) -> DuskrootSettings:
	var state := DuskrootSettings.new()
	root.add_child(state)
	state.start(path,adapters)
	return state

func state_checks() -> void:
	var path := DIR+"/state.cfg"
	var controls := FakeAdapter.new("controls")
	var audio := FakeAdapter.new("audio")
	var graphics := FakeAdapter.new("graphics")
	var state := _state(path,[controls,audio,graphics])
	check(state.applied==SettingsSchema.defaults() and state.draft==state.applied and state.saved==state.applied,"Start applies defaults when nothing is stored")
	check(controls.seen.size()==1 and audio.seen.size()==1 and graphics.seen.size()==1,"Every adapter is applied once at start")
	check(not state.set_draft("audio/master_volume",3.0) and not state.dirty(),"Invalid draft edits are refused")
	check(state.set_draft("audio/master_volume",0.4) and state.dirty() and state.value("audio/master_volume")==0.8,"Draft edits do not touch Applied")
	state.cancel_draft()
	check(not state.dirty() and state.draft_value("audio/master_volume")==0.8,"Cancel restores the Draft to Applied")
	state.set_draft("audio/master_volume",0.4)
	state.set_draft("graphics/vsync",false)
	state.reset_draft("audio")
	check(state.draft_value("audio/master_volume")==0.8 and state.draft_value("graphics/vsync")==false,"Defaults resets only its category in the Draft")
	state.cancel_draft()
	# Plain apply: adapters run, then Saved == Applied.
	state.set_draft("audio/master_volume",0.4)
	var result := state.apply_draft()
	check(result.ok and not result.confirm and state.value("audio/master_volume")==0.4 and state.saved==state.applied,"Apply applies and commits")
	check(audio.seen.size()==2 and controls.seen.size()==1,"Only the affected adapter is applied")
	check(SettingsStore.new(path).load_values()["audio/master_volume"]==0.4,"The committed value is on disk")
	# Transaction: a failing adapter rolls back the ones already applied.
	state.set_draft("audio/master_volume",0.2)
	state.set_draft("graphics/vsync",false)
	graphics.fail = true
	var failed := state.apply_draft()
	check(not failed.ok and failed.error!="" and state.value("audio/master_volume")==0.4 and state.value("graphics/vsync")==true,"A failing adapter leaves Applied unchanged")
	check(audio.seen[-1]["audio/master_volume"]==0.4 and audio.seen[-2]["audio/master_volume"]==0.2,"Already applied adapters are restored")
	check(SettingsStore.new(path).load_values()["audio/master_volume"]==0.4,"Nothing is saved after a failed apply")
	graphics.fail = false
	state.cancel_draft()
	# Display changes wait for confirmation; only confirmed values are saved.
	state.set_draft("graphics/window_mode","fullscreen")
	var pending := state.apply_draft()
	check(pending.ok and pending.confirm and state.confirming and state.value("graphics/window_mode")=="fullscreen","Display changes apply and wait for confirmation")
	check(SettingsStore.new(path).load_values()["graphics/window_mode"]=="windowed","Unconfirmed display values are not saved")
	var crash := _state(path,[FakeAdapter.new("controls"),FakeAdapter.new("audio"),FakeAdapter.new("graphics")])
	check(crash.value("graphics/window_mode")=="windowed","A restart while pending uses the confirmed values")
	crash.queue_free()
	check(not state.apply_draft().ok,"No second apply while a confirmation is pending")
	state.revert_pending()
	check(not state.confirming and state.value("graphics/window_mode")=="windowed" and graphics.seen[-1]["graphics/window_mode"]=="windowed" and not state.dirty(),"Revert restores the previous display")
	state.set_draft("graphics/window_mode","fullscreen")
	state.apply_draft()
	state._confirm_deadline = Time.get_ticks_msec()-1
	await process_frame
	await process_frame
	check(not state.confirming and state.value("graphics/window_mode")=="windowed","The confirmation times out and reverts")
	state.set_draft("graphics/window_mode","fullscreen")
	state.apply_draft()
	paused = true
	await process_frame
	check(state.seconds_left()>0.0 and state.seconds_left()<=DuskrootSettings.CONFIRM_SECONDS,"The countdown runs while the game is paused")
	paused = false
	var kept := state.confirm_pending()
	check(kept.ok and state.saved["graphics/window_mode"]=="fullscreen" and SettingsStore.new(path).load_values()["graphics/window_mode"]=="fullscreen","Confirming commits the display change")
	# Failed commit: Applied changes, Saved does not, the error is explicit.
	DirAccess.make_dir_absolute(path+".tmp")
	state.set_draft("audio/master_mute",true)
	var unsaved := state.apply_draft()
	check(not unsaved.ok and unsaved.get("applied",false) and state.value("audio/master_mute")==true and state.saved["audio/master_mute"]==false,"A failed commit is reported and never marked Saved")
	DirAccess.remove_absolute(path+".tmp")
	# Rebinding in the Draft swaps conflicts and never leaves an action empty.
	var w := "key:%d" % KEY_W
	var d := "key:%d" % KEY_D
	check(state.bind_draft("controls/move_up",0,d) and state.draft_value("controls/move_up")[0]==d and state.draft_value("controls/move_right")[0]==w,"Binding a used key swaps it with the other action")
	check(not state.bind_draft("controls/jump",0,"key:%d" % KEY_ESCAPE) and not state.bind_draft("controls/jump",5,d) and not state.bind_draft("controls/menu",0,d),"Reserved inputs, bad slots and fixed actions are refused")
	check(not state.bind_draft("controls/save_session",1,"key:%d" % KEY_E),"A swap that would leave another action without input is refused")
	state.reset_action("controls/move_up")
	check(state.draft_value("controls/move_up")==SettingsSchema.default_binding("move_up"),"Resetting one action restores its default in the Draft")
	state.cancel_draft()
	state.queue_free()

func adapter_checks() -> void:
	InputBindings.install()
	var input := InputSettingsAdapter.new()
	var values := SettingsSchema.defaults()
	values["controls/move_up"] = ["key:%d" % KEY_I,"mouse:%d" % MOUSE_BUTTON_XBUTTON1]
	values["controls/stick_deadzone"] = 0.4
	Input.action_press("move_up")
	check(input.apply(values)==OK,"The input adapter applies valid bindings")
	var keys := []
	var pads := 0
	for event: InputEvent in InputMap.action_get_events("move_up"):
		if event is InputEventKey: keys.append(event.physical_keycode)
		if event is InputEventMouseButton: keys.append(-event.button_index)
		if event is InputEventJoypadMotion or event is InputEventJoypadButton: pads += 1
	check(keys==[KEY_I,-MOUSE_BUTTON_XBUTTON1],"InputMap uses exactly the new keyboard/mouse inputs: %s" % str(keys))
	check(pads==1,"Controller events of the action are kept (left stick; the d-pad belongs to the rift tool)")
	check(not Input.is_action_pressed("move_up"),"A held action is released on rebind")
	check(is_equal_approx(InputMap.action_get_deadzone("move_left"),0.4),"The stick deadzone reaches the movement actions")
	var physics := Engine.physics_ticks_per_second
	values["graphics/fps_cap"] = 30
	check(DisplaySettingsAdapter.new(null).apply(values)==OK and Engine.max_fps==30 and Engine.physics_ticks_per_second==physics,"The FPS cap limits rendering, never physics")
	values["graphics/fps_cap"] = 0
	DisplaySettingsAdapter.new(null).apply(values)
	var audio := AudioSettingsAdapter.new()
	values["audio/master_volume"] = 0.5
	audio.apply(values)
	check(is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(0.5)) and not AudioServer.is_bus_mute(0),"Volume converts linear to dB on the Master bus")
	values["audio/master_volume"] = 0.0
	audio.apply(values)
	check(AudioServer.is_bus_mute(0),"Zero volume is a true mute")
	values["audio/master_volume"] = 0.7
	values["audio/master_mute"] = true
	audio.apply(values)
	check(AudioServer.is_bus_mute(0),"Mute mutes the Master bus")
	values["audio/master_volume"] = 5.0
	check(audio.apply(values)==ERR_INVALID_DATA and input.apply({})==ERR_INVALID_DATA,"Adapters refuse invalid values")
	input.apply(SettingsSchema.defaults())
	audio.apply(SettingsSchema.defaults())

func ui_checks() -> void:
	var path := DIR+"/ui.cfg"
	var stored := SettingsSchema.defaults()
	stored["controls/jump"] = ["key:%d" % KEY_J,""]
	SettingsStore.new(path).save_values(stored)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.settings_path = path
	root.add_child(app)
	await process_frame
	var jump_keys := []
	for event: InputEvent in InputMap.action_get_events("jump"):
		if event is InputEventKey: jump_keys.append(event.physical_keycode)
	check(jump_keys==[KEY_J] and app.settings.value("controls/jump")==stored["controls/jump"],"Stored bindings are applied at startup, before play")
	var settings_button := app.menu_items.find_child("SettingsButton",true,false) as Button
	check(settings_button!=null,"The main menu offers Settings")
	settings_button.pressed.emit()
	var menu: SettingsMenu = app.settings_menu
	check(menu.is_open() and app.menu_open and app.player==null and app.world_root==null,"Settings open modally in the title menu, before any world exists")
	var apply := app.menu_items.find_child("Apply",true,false) as Button
	check(apply!=null and apply.disabled and app.menu_items.find_child("Tab_controls",true,false)!=null,"Settings start clean with tabs and a disabled Apply")
	# Floating components: no panels, focus shows the gem (redesign 2026-09-24).
	var language := app.menu_items.find_child("Language",true,false) as MenuOption
	check(language!=null and language.labels.size()==3,"General offers the language switch (System/English/Deutsch)")
	language.grab_focus()
	await process_frame
	check(language.gem.visible and not (app.menu_items.find_child("Tab_audio",true,false) as MenuEntry).gem.visible,"Only the focused entry shows the gem")
	(app.menu_items.find_child("Tab_controls",true,false) as Button).pressed.emit()
	# Capture: the opening event is ignored, the next key binds.
	var slot := app.menu_items.find_child("Bind_jump",true,false).find_child("Slot1",true,false) as Button
	slot.pressed.emit()
	menu._input(_key(KEY_L))
	check(app.settings.draft_value("controls/jump")[1]=="","The event that opened capture is never bound")
	await process_frame
	await process_frame
	menu._input(_key(KEY_L))
	check(app.settings.draft_value("controls/jump")==["key:%d" % KEY_J,"key:%d" % KEY_L] and not menu.is_capturing(),"The next key is captured into the Draft")
	check(app.menu_items.find_child("DirtyNotice",true,false)!=null and not (app.menu_items.find_child("Apply",true,false) as Button).disabled,"Unapplied changes are visible")
	# Escape cancels a capture without binding it.
	(app.menu_items.find_child("Bind_sit",true,false).find_child("Slot1",true,false) as Button).pressed.emit()
	await process_frame
	await process_frame
	menu._input(_key(KEY_ESCAPE))
	check(not menu.is_capturing() and app.settings.draft_value("controls/sit")[1]=="" and menu.is_open(),"Escape cancels capture and stays in Settings")
	(app.menu_items.find_child("Apply",true,false) as Button).pressed.emit()
	check(app.settings.value("controls/jump")[1]=="key:%d" % KEY_L and SettingsStore.new(path).load_values()["controls/jump"][1]=="key:%d" % KEY_L,"Apply activates and saves the binding")
	check(app.menu_items.find_child("SettingsStatus",true,false)!=null,"Apply shows its result")
	# Graphics: a display change shows the countdown; Back reverts it.
	(app.menu_items.find_child("Tab_graphics",true,false) as Button).pressed.emit()
	var mode := app.menu_items.find_child("WindowMode",true,false) as MenuOption
	check(mode!=null and app.menu_items.find_child("VSync",true,false)!=null and app.menu_items.find_child("FpsCap",true,false)!=null,"Graphics lists display mode, VSync and FPS cap")
	mode.step(1)
	(app.menu_items.find_child("Apply",true,false) as Button).pressed.emit()
	check(app.settings.confirming and app.menu_items.find_child("Countdown",true,false)!=null,"A display change asks for timed confirmation")
	menu.back()
	check(not app.settings.confirming and app.settings.value("graphics/window_mode")=="windowed","Back during the countdown reverts the display change")
	# Leaving with unapplied edits discards them.
	(app.menu_items.find_child("Tab_audio",true,false) as Button).pressed.emit()
	app.settings.set_draft("audio/master_volume",0.1)
	menu.back()
	check(not menu.is_open() and not app.settings.dirty() and app.settings.value("audio/master_volume")==0.8,"Back discards unapplied edits and returns to the menu")
	check(app.menu_items.find_child("SettingsButton",true,false)!=null,"The main menu is shown again")
	# Language: German applies at once and re-labels the menus.
	DuskrootLocale.forced = ""
	app.settings.set_draft("general/language","de")
	check(app.settings.apply_draft().ok and TranslationServer.get_locale()=="de" and DuskrootLocale.t("MENU_PLAY")=="Spielen","German applies through the settings")
	app.show_menu()
	check((app.menu_items.find_child("PlayButton",true,false) as Button).text=="Spielen" and (app.menu_items.find_child("SettingsButton",true,false) as Button).text=="Einstellungen","The title is German")
	app.settings.set_draft("general/language","en")
	app.settings.apply_draft()
	app.show_menu()
	check((app.menu_items.find_child("PlayButton",true,false) as Button).text=="Play","Switching back to English re-labels the title")
	DuskrootLocale.forced = "en"
	app.queue_free()
	await process_frame
	InputSettingsAdapter.new().apply(SettingsSchema.defaults())

func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event
