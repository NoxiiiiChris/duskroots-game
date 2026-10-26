extends SceneTree
## Review captures of the menus with the codex look (A4.95), in a window
## (run only with the user's release):
##     Godot --path game --script res://tests/capture_menu_codex.gd [-- WIDTHxHEIGHT] [--menus-only]
## `--menus-only` stops before the worlds are made and loaded (title, Play,
## credits, settings).
## Writes artifacts/a495-menus/<size>_<screen>.png: title (and with the rune
## stone before its second entry), credits, the settings in the codex, world
## list (two worlds, one with statistics), delete confirmation (and its lit
## Delete), the loading screen at several points of a real load, the opened
## world and the pause menu (and with its second entry lit). Uses the test catalogue, never the player's worlds, and removes its
## two worlds again.

const DEFAULT_SIZE := Vector2i(1920,1080)
const MENUS_ONLY_FLAG := "--menus-only"
const SETTLE_FRAMES := 20
## A loading shot every this many frames while the load runs.
const LOAD_SHOT_FRAMES := 12
const MAX_LOAD_SHOTS := 8
## Shots while the title's codex opens (one per two beats).
const OPEN_SHOTS := 7
const FLIGHT_SHOTS := 8
const WAIT_MSEC := 180000
const NOW := 1800000000

var app: Node
var directory := ""
var prefix := ""

func _initialize() -> void:
	call_deferred("run")

func shot(screen: String) -> void:
	for frame in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%s_%s.png" % [directory,prefix,screen]
	var error := root.get_texture().get_image().save_png(path)
	print("capture ",path," ",error_string(error))

## The settings in the open codex: every category, the binding pages, a
## listening slot and the same pages in German.
func settings_shots() -> void:
	var settings_menu: SettingsMenu = app.settings_menu
	app.show_settings()
	await create_timer(1.6).timeout
	await shot("settings_general")
	for which: String in ["graphics","audio","controls"]:
		settings_menu.show_category(which)
		await shot("settings_"+which)
	settings_menu.turn_page(1)
	await create_timer(1.2).timeout
	await shot("settings_controls_page2")
	settings_menu.turn_page(-1)
	await create_timer(1.2).timeout
	settings_menu.start_capture("controls/"+str(SettingsSchema.REBINDABLE[1]),0)
	await shot("settings_capture")
	settings_menu.back()
	settings_menu.show_group(SettingsPages.GROUP_CONTROLLER)
	await shot("settings_controller")
	DuskrootLocale.forced = "de"
	DuskrootLocale.apply("de")
	for which: String in ["audio","graphics","controls"]:
		settings_menu.show_category(which)
		await shot("settings_%s_de" % which)
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	settings_menu.show_group(SettingsPages.GROUP_KEYS)
	settings_menu.back()
	while settings_menu.is_open(): await process_frame

func run() -> void:
	var size := DEFAULT_SIZE
	for argument: String in OS.get_cmdline_user_args():
		var parts := argument.split("x")
		if parts.size()==2 and parts[0].is_valid_int() and parts[1].is_valid_int(): size = Vector2i(int(parts[0]),int(parts[1]))
	directory = ProjectSettings.globalize_path("res://../artifacts/a495-menus")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# The app's display settings size the window when it starts, so the review
	# size is set after that. A window larger than its screen is shrunk: take the first
	# screen that holds it, and name the shots after the size really drawn.
	for screen in range(DisplayServer.get_screen_count()):
		var usable := DisplayServer.screen_get_usable_rect(screen).size
		if usable.x>=size.x and usable.y>=size.y:
			root.current_screen = screen
			break
	root.size = size
	for frame in range(SETTLE_FRAMES): await process_frame
	var drawn := root.get_texture().get_image().get_size()
	prefix = "%dx%d" % [drawn.x,drawn.y]
	if drawn!=size: print("capture: asked for ",size,", the window draws ",drawn)
	for old: WorldDescriptor in app.catalogue.list(): app.catalogue.delete(old.world_id)
	await shot("title")
	await _shot_focused("SettingsButton","title_second")
	(app.menu_items.find_child("PlayButton",true,false) as Control).grab_focus()
	# Play: the codex opens (a shot per beat), then the calm fade.
	var book := app.menu_items.find_child("TitleBook",true,false) as CodexBook
	if book!=null:
		(app.menu_items.find_child("PlayButton",true,false) as MenuEntry).pressed.emit()
		var beat := 0
		while app.world_menu.view!="list" and beat<OPEN_SHOTS:
			await create_timer(CodexBook.BEAT_SECONDS*2.0).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_title_open_%d.png" % [directory,prefix,beat])
			beat += 1
		for frame in range(SETTLE_FRAMES*3): await process_frame
		app.world_menu.back()
	app.show_credits()
	await shot("credits")
	await settings_shots()
	app.show_menu()
	if OS.get_cmdline_user_args().has(MENUS_ONLY_FLAG):
		await _quit_quietly()
		return
	var first: WorldDescriptor = app.catalogue.create("Erdenruh","4821937").descriptor
	var second: WorldDescriptor = app.catalogue.create("Nebelhain","77120458").descriptor
	var stats := WorldStats.new()
	stats.add_play(14.0*3600.0+32.0*60.0)
	stats.store(app.catalogue.stats_path(first),int(Time.get_unix_time_from_system())-2*86400)
	app.show_worlds()
	await shot("worlds")
	app.world_menu._preview_world(second.world_id)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_worlds_pulse.png" % [directory,prefix])
	app.world_menu._preview_world(first.world_id)
	# The world's details in the open codex.
	app.world_menu.show_details()
	if app.world_menu.book!=null:
		await create_timer(CodexBook.BEAT_SECONDS*4.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_details_opening.png" % [directory,prefix])
		await create_timer(1.0).timeout
		await shot("details")
		app.world_menu.back()
		await create_timer(1.6).timeout
	# A new world on one spread, then Create: the planet's flight.
	app.world_menu.show_new()
	if app.world_menu.book!=null:
		await create_timer(1.4).timeout
		await shot("new_world")
		var book_now: CodexBook = app.world_menu.book
		var choice := book_now.content(CodexBook.Side.RIGHT) as ElementChoicePage
		choice.choose("flame")
		(choice.find_child("ElementConfirm",true,false) as Button).pressed.emit()
		var flown := 0
		while app.world_menu.flight!=null and flown<FLIGHT_SHOTS:
			await create_timer(0.25).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_flight_%d.png" % [directory,prefix,flown])
			flown += 1
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_flight_landed.png" % [directory,prefix])
		var made: WorldDescriptor = app.world_menu.selected
		app.cancel_load()
		if made!=null: app.catalogue.delete(made.world_id)
		app.world_menu.show_list()
	app.world_menu._preview_world(first.world_id)
	app.world_menu._confirm_delete()
	await shot("delete")
	await _shot_focused("ConfirmDelete","delete_lit")
	app.world_menu.back()
	print("before the load: preload ",app.shared_preload.counters()," warm-up ",app.warmup.counters()," at ",Time.get_ticks_msec()," ms")
	# A real load.
	var opened := Time.get_ticks_msec()
	app.open_world(first,"flame")
	print("open_world returned after ",Time.get_ticks_msec()-opened," ms")
	app.load_job.phase_finished.connect(func(id: String) -> void: print("phase ",id," done after ",Time.get_ticks_msec()-opened," ms, preload ",app.shared_preload.counters()," warm-up ",app.warmup.counters()))
	var waited := Time.get_ticks_msec()
	var frame := 0
	var shots := 0
	while not app.world_ready and Time.get_ticks_msec()-waited<WAIT_MSEC:
		await process_frame
		frame += 1
		if frame%LOAD_SHOT_FRAMES==1 and shots<MAX_LOAD_SHOTS and app.load_job!=null:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_loading_%d_%s.png" % [directory,prefix,shots,app.load_job.phase()])
			shots += 1
	print("world ready ",app.world_ready," after ",Time.get_ticks_msec()-waited," ms")
	await shot("world")
	app.show_menu()
	await shot("pause")
	await _shot_focused("SaveButton","pause_second")
	app.resume()
	app.close_world(false)
	app.show_menu()
	app.catalogue.delete(first.world_id)
	app.catalogue.delete(second.world_id)
	await _quit_quietly()

## A shot with `entry` lit, once the rune stone has glided there.
func _shot_focused(entry: String, screen: String) -> void:
	var found := app.menu_items.find_child(entry,true,false) as Control
	if found==null: return
	found.grab_focus()
	await create_timer(MenuMarker.GLIDE_SECONDS*2.0).timeout
	await shot(screen)

## Stops the app's sounds, frees it and quits.
func _quit_quietly() -> void:
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for wait in range(SETTLE_FRAMES): await process_frame
	quit(0)
