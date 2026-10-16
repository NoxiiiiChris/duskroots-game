extends SceneTree
## The settings in the open codex (A4.95), headless on the app:
##   * the codex opens with the categories as text on the left and the rows
##     of the category on the right; every page fits its sheet in English and
##     in German;
##   * an option row steps its value into the draft, the dirty note and Apply
##     follow; Back discards the draft; Defaults resets the category;
##   * a bar moves by steps and keeps the right page while it changes;
##   * Controls: groups with counts, binding rows with two slots, paged with
##     the book's turn; a slot listens modally (the opening event and Escape
##     are not taken, a reserved input is refused), a new key is bound, a
##     conflict swaps and is told on the page, delete resets the action;
##   * a display change asks for its confirmation on the page and reverts;
##   * Back closes the book and returns to the title. The player's settings
##     file is never touched: test runs use their own.

const QUIET_FRAMES := 30
const WAIT_FRAMES := 600

var checks := 0
var failures := 0
var app: Node
var menu: SettingsMenu

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func page(side: int) -> CodexPage:
	return menu.book.content(side) as CodexPage

func left(node_name: String) -> Node:
	return page(CodexBook.Side.LEFT).find_child(node_name,true,false)

func right(node_name: String) -> Node:
	return page(CodexBook.Side.RIGHT).find_child(node_name,true,false)

## A page fits its sheet, or scrolls inside it: then its column stays in the
## sheet's width and its scroller in the sheet.
func fits(side: int) -> bool:
	var sheet := page(side)
	var room := menu.book.page_size.y-CodexPage.MARGIN_TOP-CodexPage.MARGIN_BOTTOM
	if sheet.scroll==null: return sheet.column.get_combined_minimum_size().y<=room
	return sheet.scroll.size.y<=room and sheet.column.get_combined_minimum_size().x<=sheet.page_width-2*CodexPage.MARGIN_SIDE

func key(code: Key, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	return event

func rest() -> void:
	var waited := 0
	while menu.book!=null and not menu.book.at_rest() and waited<WAIT_FRAMES:
		menu.book.advance(0.1)
		await process_frame
		waited += 1

func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	menu = app.settings_menu
	check(app.settings_path.begins_with("user://duskroot_test_runs/"),"test runs use their own settings file")
	app.settings.reset_draft()
	app.settings.apply_draft()
	# The defaults may change the display (headless: the window mode), which
	# waits for its confirmation; the test starts from them confirmed.
	if app.settings.confirming: app.settings.confirm_pending()
	app.show_settings()
	check(menu.is_open() and menu.book!=null and menu.book.current_clip()==CodexBook.OPEN,"the settings open the codex")
	await rest()
	check(left("Tab_general") is CodexPage.InkChoice and (left("Tab_general") as CodexPage.InkChoice).marked and left("Tab_general").has_focus(),"the categories are text on the left, the open one marked and focused")
	check(left("Group_keys")==null and not (left("Apply") as Button).focus_mode==Control.FOCUS_ALL,"groups show only under Controls; Apply waits for a change")
	# Every page fits its sheet, in both languages.
	for language: String in ["en","de"]:
		DuskrootLocale.forced = language
		DuskrootLocale.apply(language)
		for which: String in SettingsSchema.CATEGORIES:
			for group: String in (SettingsPages.groups_of(which) if not SettingsPages.groups_of(which).is_empty() else [SettingsPages.GROUP_KEYS]):
				menu.show_category(which)
				menu.show_group(group)
				await process_frame
				await process_frame
				check(fits(CodexBook.Side.LEFT) and fits(CodexBook.Side.RIGHT),"%s / %s fits its sheets (%s)" % [which,group,language])
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	# An option row edits the draft.
	menu.show_category("general")
	await process_frame
	var language_row := right("Language") as InkControls.Option
	check(language_row!=null and language_row.index==0,"the language row shows the saved value")
	language_row.step(1)
	check(app.settings.draft_value("general/language")=="en" and app.settings.dirty() and left("DirtyNotice")!=null and (left("Apply") as Button).focus_mode==Control.FOCUS_ALL,"stepping a value edits the draft; the page says so and Apply is ready")
	check((right("Language") as Control).has_focus(),"the edited row keeps the focus")
	menu.defaults()
	check(app.settings.draft_value("general/language")=="system" and (left("SettingsStatus") as Label).text==DuskrootLocale.t("SET_DEFAULTS_LOADED"),"Defaults resets the category and says so")
	# A bar.
	menu.show_category("audio")
	await process_frame
	var bar := right("MasterVolume") as InkControls.Bar
	var before := bar.value
	bar.set_value(before-0.1)
	check(is_equal_approx(float(app.settings.draft_value("audio/master_volume")),before-0.1) and right("MasterVolume")==bar and left("DirtyNotice")!=null,"a bar edits the draft and stays in place while it moves")
	menu.apply()
	check(not app.settings.dirty() and is_equal_approx(float(app.settings.value("audio/master_volume")),before-0.1) and (left("SettingsStatus") as Label).text==DuskrootLocale.t("SET_SAVED"),"Apply saves the draft")
	# Controls: groups, paged binding rows.
	menu.show_category("controls")
	await process_frame
	var keys := left("Group_keys") as CodexPage.InkChoice
	check(keys!=null and keys.marked and keys.tail==str(SettingsSchema.REBINDABLE.size()) and left("Group_controller")!=null,"Controls lists its groups with their counts")
	var first_action: String = SettingsSchema.REBINDABLE[0]
	var later_action: String = SettingsSchema.REBINDABLE[SettingsPages.BINDING_ROWS]
	check(right("Bind_"+first_action)!=null and right("Bind_"+later_action)==null and (right("PageCount") as Label).text=="Page 1 / %d" % SettingsPages.binding_pages("keys"),"the first page shows the first binding rows")
	var slot := right(SettingsPages.slot_name(first_action,0)) as InkControls.Slot
	check(slot!=null and slot.input==str(app.settings.draft_value("controls/"+first_action)[0]) and InputIcons.texture(slot.input,InputIcons.STYLE_INK)!=null,"a slot shows its input with an ink icon")
	(right("PageNext") as Button).pressed.emit()
	check(menu.book.current_clip()==CodexBook.TURN_FORWARD,"the next page turns the sheet")
	await rest()
	var last_action: String = SettingsSchema.REBINDABLE[SettingsSchema.REBINDABLE.size()-1]
	check(menu.binding_page==1 and left("Bind_"+later_action)!=null and right("Bind_"+last_action)!=null and left("Tab_general")==null
		and right("Bind_"+first_action)==null and left("Bind_"+first_action)==null,"the turned spread shows the later rows on both pages, the index is not repeated")
	var spread := SettingsPages.sheet("keys",1,CodexBook.Side.LEFT)+SettingsPages.sheet("keys",1,CodexBook.Side.RIGHT)
	check(spread==SettingsSchema.REBINDABLE.slice(SettingsPages.BINDING_ROWS) and absi(SettingsPages.sheet("keys",1,CodexBook.Side.LEFT).size()-SettingsPages.sheet("keys",1,CodexBook.Side.RIGHT).size())<=1,
		"the last spread shares its rows out evenly")
	(right("PagePrev") as Button).pressed.emit()
	await rest()
	check(menu.binding_page==0 and right("Bind_"+first_action)!=null and left("Tab_controls")!=null,"and back to the index")
	(right("PageNext") as Button).pressed.emit()
	await rest()
	menu.back()
	await rest()
	check(menu.is_open() and menu.binding_page==0 and left("Tab_controls")!=null,"Back on a later spread turns to the index first")
	# Modal capture.
	var id := "controls/"+first_action
	(right(SettingsPages.slot_name(first_action,1)) as InkControls.Slot).pressed.emit()
	check(menu.is_capturing() and (right(SettingsPages.slot_name(first_action,1)) as InkControls.Slot).listening and (left("SettingsStatus") as Label).text==DuskrootLocale.t("SET_CAPTURE_HINT"),"a pressed slot listens and the page says how")
	menu._input(key(KEY_K))
	check(menu.is_capturing() and app.settings.draft_value(id)[1]!="key:%d" % KEY_K,"the event that opened the capture is not taken")
	await process_frame
	await process_frame
	menu._input(key(KEY_K,false))
	menu._input(InputEventMouseButton.new())
	check(menu.is_capturing(),"releases are ignored")
	var reserved := InputEventMouseButton.new()
	reserved.button_index = MOUSE_BUTTON_LEFT
	reserved.pressed = true
	menu._input(reserved)
	check(menu.is_capturing() and menu.status_is_error and (left("SettingsStatus") as Label).text==DuskrootLocale.t("SET_RESERVED"),"a reserved input is refused on the page")
	menu._input(key(KEY_K))
	check(not menu.is_capturing() and app.settings.draft_value(id)[1]=="key:%d" % KEY_K and (right(SettingsPages.slot_name(first_action,1)) as Control).has_focus(),"a pressed key is bound and the slot keeps the focus")
	# A conflict swaps and is told.
	var other: String = SettingsSchema.REBINDABLE[1]
	var taken: String = app.settings.draft_value("controls/"+other)[0]
	menu.start_capture(id,0)
	await process_frame
	await process_frame
	var pressed := SettingsSchema.event_from_input(taken)
	pressed.set("pressed",true)
	menu._input(pressed)
	check(app.settings.draft_value(id)[0]==taken and not taken in app.settings.draft_value("controls/"+other) and (left("SettingsStatus") as Label).text==DuskrootLocale.t("SET_SWAPPED") % DuskrootLocale.t(SettingsSchema.ACTION_LABELS[other]),"an input in use swaps and the page tells with which action")
	# Escape leaves the capture, not the screen.
	menu.start_capture(id,0)
	await process_frame
	await process_frame
	menu._input(key(KEY_ESCAPE))
	check(not menu.is_capturing() and menu.is_open() and app.settings.draft_value(id)[0]==taken,"Escape cancels the capture only")
	(right(SettingsPages.slot_name(first_action,0)) as InkControls.Slot).reset_requested.emit()
	check(app.settings.draft_value(id)==SettingsSchema.default_binding(first_action),"delete on a slot gives the action its default again")
	menu.show_group(SettingsPages.GROUP_CONTROLLER)
	await process_frame
	check(right("StickDeadzone") is InkControls.Bar and right("Bind_"+first_action)==null,"the controller's page shows the deadzone only")
	# A display change waits for its confirmation and reverts.
	app.settings.cancel_draft()
	menu.show_category("graphics")
	await process_frame
	var vsync_before: bool = app.settings.value("graphics/vsync")
	(right("WindowSize") as InkControls.Option).step(1)
	menu.apply()
	if app.settings.confirming:
		check(right("Countdown")!=null and right("Keep")!=null and right("Revert")!=null and left("Apply")==null,"a display change asks for its confirmation on the page")
		menu.back()
		check(not app.settings.confirming and right("WindowSize")!=null and menu.is_open(),"Back reverts the display change and stays in the settings")
	else:
		check(right("WindowSize")!=null,"without a display the change applies without a confirmation")
	check(app.settings.value("graphics/vsync")==vsync_before,"other settings stay as they were")
	# The frame cap: the screen's refresh rate by default, no cap without a display.
	var cap := SettingsSchema.definition("graphics/fps_cap")
	check(cap.default==DisplaySettingsAdapter.FPS_CAP_SCREEN and SettingsSchema.validate("graphics/fps_cap",DisplaySettingsAdapter.FPS_CAP_SCREEN)!=null and SettingsSchema.validate("graphics/fps_cap",17)==null,"the frame cap defaults to the screen's refresh rate and takes its steps only")
	var display_adapter := DisplaySettingsAdapter.new(root)
	display_adapter.fps_cap = 90
	check(display_adapter.frame_cap()==90,"a number caps as it is")
	display_adapter.fps_cap = DisplaySettingsAdapter.FPS_CAP_SCREEN
	var expected := DisplaySettingsAdapter.FPS_UNCAPPED
	if DisplaySettingsAdapter.has_display():
		var rate := DisplayServer.screen_get_refresh_rate(root.current_screen)
		expected = roundi(rate) if rate>0.0 else DisplaySettingsAdapter.FPS_CAP_FALLBACK
	check(display_adapter.frame_cap()==expected,"the screen's step is its refresh rate, and no cap without a display")
	# Quality: one owner per id, the preset row, the adapter's consumer.
	var owners := {}
	for adapter: Object in app.settings.adapters:
		for owned: String in adapter.ids(): owners[owned] = int(owners.get(owned,0))+1
	var single := true
	for known: String in SettingsSchema.ids(): single = single and int(owners.get(known,0))==1
	check(single,"every setting has exactly one adapter")
	for quality: String in GraphicsQualitySettingsAdapter.IDS:
		var entry := SettingsSchema.definition(quality)
		check(entry.get("type","")=="enum" and not SettingsSchema.requires_confirmation(quality) and SettingsSchema.validate(quality,"no such step")==null,"%s is an enum of named steps without a confirmation" % quality)
		check(GraphicsQualitySettingsAdapter.PRESETS[GraphicsQualitySettingsAdapter.PRESET_HIGH][quality]==entry.default,"%s: the default is the High preset" % quality)
	menu.show_group(SettingsPages.GROUP_QUALITY)
	await process_frame
	var preset := right("QualityPreset") as InkControls.Option
	check(preset!=null and preset.index==0 and preset.labels.size()==GraphicsQualitySettingsAdapter.PRESET_ORDER.size(),"the preset row shows High on the defaults")
	preset.step(1)
	check(app.settings.draft_value(TerrainShadowMesh.SETTING)==TerrainShadowMesh.EFFICIENT and (right("TerrainShadows") as InkControls.Option).index==1 and (right("QualityPreset") as Control).has_focus(),"a preset writes its rows and keeps the focus")
	check(app.settings.draft_value(RenderResolution.SETTING)==RenderResolution.MEDIUM and (right("RenderResolution") as InkControls.Option).index==1,"the preset writes the render resolution's row too")
	(right("TerrainShadows") as InkControls.Option).step(1)
	check((right("QualityPreset") as InkControls.Option).index==GraphicsQualitySettingsAdapter.PRESET_ORDER.size(),"a mix of the rows shows as the player's own")
	(right("RenderResolution") as InkControls.Option).step(1)
	check((right("QualityPreset") as InkControls.Option).index==2,"the preset row follows its rows")
	menu.apply()
	check(TerrainShadowMesh.mode==TerrainShadowMesh.FAST,"an applied step reaches the terrain's shadow at once")
	# The 3D picture's size: the step's divisor on a screen of the surface's own scale.
	var surplus := RenderResolution.divisor(RenderResolution.HIGH,DisplayServer.screen_get_max_scale(),DisplayServer.screen_get_scale(root.current_screen))
	check(RenderResolution.step==RenderResolution.LOW and is_equal_approx(root.scaling_3d_scale,1.0/float(surplus*int(RenderResolution.DIVISOR[RenderResolution.LOW]))),"an applied step reaches the window's 3D picture at once")
	menu.defaults()
	menu.apply()
	check(TerrainShadowMesh.mode==TerrainShadowMesh.FULL and app.settings.value(TerrainShadowMesh.SETTING)==TerrainShadowMesh.FULL,"Defaults restores today's picture")
	check(RenderResolution.step==RenderResolution.HIGH and is_equal_approx(root.scaling_3d_scale,1.0/float(surplus)),"Defaults draws the screen's own pixels again")
	# The divisor: the step's, times the surface pixels on one of the screen's.
	check(RenderResolution.divisor(RenderResolution.HIGH,2.0,2.0)==1 and RenderResolution.divisor(RenderResolution.HIGH,1.0,1.0)==1,"High on a screen of the surface's scale is every pixel")
	check(RenderResolution.divisor(RenderResolution.HIGH,2.0,1.0)==2,"High on a 1x monitor beside a 2x display is half the surface: the panel's pixels")
	check(RenderResolution.divisor(RenderResolution.MEDIUM,2.0,2.0)==2 and RenderResolution.divisor(RenderResolution.LOW,2.0,2.0)==3,"Medium is a half, Low a third")
	check(RenderResolution.divisor(RenderResolution.MEDIUM,2.0,1.0)==4 and RenderResolution.divisor("no such step",1.0,1.0)==1,"the steps multiply with the screen's surplus; an unknown step is High")
	# The Display page scrolls inside its sheet: the last row comes into view
	# with the key focus, and the mark shows only while there is room.
	menu.show_group(SettingsPages.GROUP_DISPLAY)
	await process_frame
	await process_frame
	var display := page(CodexBook.Side.RIGHT)
	var last := right("ShowFps") as Control
	check(display.scroll!=null and last!=null,"the Display page scrolls and holds the frame rate row")
	if display.scroll_room()>0.0:
		last.grab_focus()
		await process_frame
		await process_frame
		var view := display.scroll.get_global_rect()
		var row := last.get_global_rect()
		check(display.scroll.scroll_vertical>0 and row.position.y>=view.position.y-0.5 and row.end.y<=view.end.y+0.5,"the focused last row is scrolled into the sheet")
	# The frame rate display: off by default, the row reaches the HUD's label.
	check(not app.display_adapter.show_fps and (app.diagnostics==null or not app.diagnostics.visible),"the frame rate is hidden by default")
	(right("ShowFps") as InkControls.Option).step(1)
	menu.apply()
	check(app.display_adapter.show_fps and (app.diagnostics==null or app.diagnostics.visible),"the frame rate row shows the HUD's frame rate")
	(right("ShowFps") as InkControls.Option).step(-1)
	menu.apply()
	check(not app.display_adapter.show_fps,"and hides it again")
	# The HUD's sizes (user 2026-10-16): a row per segment, 50..150 %, applied to the segments.
	menu.show_group(SettingsPages.GROUP_HUD)
	await process_frame
	var rows: Array[String] = []
	for segment: String in HudScaleSettingsAdapter.SEGMENTS:
		var row := right(segment.get_file().to_pascal_case()) as InkControls.Option
		if row!=null and row.index==2 and row.labels.size()==HudScaleSettingsAdapter.SIZES.size(): rows.append(row.name)
	check(rows.size()==HudScaleSettingsAdapter.SEGMENTS.size(),"the HUD group has a size row per segment at 100 %% (%s)" % [rows])
	(right("HudVitals") as InkControls.Option).step(-1)
	(right("HudWheel") as InkControls.Option).step(1)
	(right("HudPanels") as InkControls.Option).step(-2)
	menu.apply()
	var panels_halved := true
	for panel: ArtefactPanel in [app.fusion,app.core_panel,app.chest_panel]: panels_halved = panels_halved and is_equal_approx(panel.hud_size,0.5)
	check(is_equal_approx(app.hud.vitals_size,0.75) and is_equal_approx(app.hud.clock_size,1.0) and is_equal_approx(app.wheel_hud.hud_size,1.25)
		and panels_halved and is_equal_approx(app.mob_bars.hud_size,1.0) and is_equal_approx(app.tool_hud.hud_size,1.0),"an applied size reaches its segment, and only its own")
	check(SettingsSchema.validate(HudScaleSettingsAdapter.VITALS,0.6)==null and SettingsSchema.validate(HudScaleSettingsAdapter.VITALS,1.25)==1.25,"a size is one of the 25 % steps")
	menu.defaults()
	menu.apply()
	check(is_equal_approx(app.hud.vitals_size,1.0) and is_equal_approx(app.wheel_hud.hud_size,1.0),"Defaults brings every segment back to 100 %")
	# Back discards the draft, closes the book and returns to the title.
	menu.show_category("general")
	await process_frame
	(right("Language") as InkControls.Option).step(1)
	(left("Back") as Button).pressed.emit()
	check(not app.settings.dirty() and menu.book.current_clip()==CodexBook.CLOSE,"Back discards the draft and closes the book")
	var waited := 0
	while menu.is_open() and waited<WAIT_FRAMES:
		await process_frame
		waited += 1
	check(not menu.is_open() and app.menu_items.find_child("TitleLogo",true,false)!=null,"then the title is back")
	app.settings.reset_draft()
	app.settings.apply_draft()
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
	print("SETTINGS MENU TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
