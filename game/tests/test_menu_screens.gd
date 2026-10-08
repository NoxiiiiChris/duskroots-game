extends SceneTree
## Floating menu screens with the codex look (A4.95), headless on the app:
##   * title: the closed codex beside the logo, ornament, the four entries,
##     credits and back; Play opens the codex and fades to the worlds;
##   * world list: the planet in its medallion orbit, created / last played /
##     play time of the selected world, a row per world with its own line, a
##     dash where a world has no statistics, the veins pulse on a world change;
##   * the delete confirmation keeps the orbit and deletes only on confirm.
## The loading and pause screens are checked with a real load in
## test_load_job.gd.

const QUIET_FRAMES := 30
## Frames the open clip and the fade may take.
const FADE_WAIT_FRAMES := 600
const NOW := 1800000000

var checks := 0
var failures := 0
var app: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func find(node_name: String) -> Node:
	return app.menu_items.find_child(node_name,true,false)

func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# Earlier runs may have left worlds behind in the test catalogue.
	for old: WorldDescriptor in app.catalogue.list(): app.catalogue.delete(old.world_id)
	# Title.
	check(app.app_state=="title" and find("TitleLogo")!=null,"the title shows the logo")
	check(_ornaments()==1,"the title carries the codex ornament")
	var names: Array = ["PlayButton","SettingsButton","CreditsButton","QuitButton"]
	check(names.all(func(entry: String) -> bool: return find(entry) is MenuEntry),"the title has its four entries")
	check(find("PlayButton").has_focus(),"Play has the focus")
	app.show_credits()
	check(_ornaments()==1 and find("TitleLogo")==null,"the credits replace the title")
	app.show_menu()
	check(find("TitleLogo")!=null,"back from the credits")
	# The closed codex floats beside the title; Play opens it, then the fade.
	var book := find("TitleBook") as CodexBook
	check(book!=null and book.ready_to_show and book.current_clip()==CodexBook.CLOSED,"the closed codex floats on the title")
	check(TitleScreen.book_scale(Vector2(960,540),Vector2i(432,360))==1 and TitleScreen.book_scale(Vector2(1280,800),Vector2i(432,360))==1
		and TitleScreen.book_scale(Vector2(1440,900),Vector2i(432,360))==TitleScreen.BOOK_SCALE_LARGE,"the codex takes the large scale only where it fits")
	var first: WorldDescriptor = app.catalogue.create("Erdenruh","4821937").descriptor
	var second: WorldDescriptor = app.catalogue.create("Nebelhain","77120458").descriptor
	var stats := WorldStats.new()
	stats.add_play(14.0*3600.0+32.0*60.0)
	check(stats.store(app.catalogue.stats_path(first),NOW)==OK,"the first world gets statistics")
	(find("PlayButton") as MenuEntry).pressed.emit()
	check(book.current_clip()==CodexBook.OPEN and (find("PlayButton") as MenuEntry).disabled and app.world_menu.view=="","Play opens the codex first; the entries rest")
	(find("PlayButton") as MenuEntry).pressed.emit()
	check(book.current_clip()==CodexBook.OPEN and book.current_frame()==0,"a second press changes nothing")
	for frame in range(FADE_WAIT_FRAMES):
		await process_frame
		if app.world_menu.view=="list": break
	check(app.world_menu.view=="list" and find("TitleBook")==null,"the calm fade leads to the world list")
	for frame in range(FADE_WAIT_FRAMES):
		await process_frame
		if app.menu.find_child("FadeVeil",true,false)==null: break
	check(app.menu.find_child("FadeVeil",true,false)==null,"the fade's veil is gone again")
	# World list.
	var menu: WorldMenu = app.world_menu
	check(menu.view=="list" and menu.worlds.size()==2,"the list shows both worlds")
	check(menu.orbit!=null and find("PlanetOrbit")==menu.orbit and menu.preview.get_parent()==menu.orbit,"the planet sits in the medallion orbit")
	check(menu.orbit.pixel_scale in [WorldMenu.PLANET_SCALE_SMALL,WorldMenu.PLANET_SCALE_LARGE],"the orbit uses a whole pixel scale")
	check(Rect2(menu.preview.position,menu.preview.size)==menu.orbit.planet_rect(),"the planet fills the orbit's slot")
	check(_ornaments()==1,"the list heading carries the ornament")
	var played_first := find("Played_"+first.world_id) as Label
	var played_second := find("Played_"+second.world_id) as Label
	check(played_first!=null and played_first.text.ends_with("14 h 32 min"),"a row shows its play time (%s)" % (played_first.text if played_first!=null else ""))
	check(played_second!=null and played_second.text=="–  ·  –","a world without statistics shows dashes")
	menu._preview_world(first.world_id)
	var info := find("WorldInfo") as Label
	check(info!=null and info.text.begins_with("Created ") and info.text.contains("Last played") and info.text.ends_with("14 h 32 min"),"the selected world shows created, last played and play time")
	check(find("WorldCaption").text=="Erdenruh","the caption names the selected world")
	menu.orbit.advance(1.0)
	var calm: float = menu.orbit.state().pulse
	menu._preview_world(second.world_id)
	check(menu.selected.world_id==second.world_id and is_equal_approx(menu.orbit.state().pulse,1.0) and calm<0.5,"the veins pulse when another world takes the orbit")
	check(info.text.contains("Last played –"),"the info line follows the selection")
	check(find("World_"+first.world_id) is MenuEntry and find("NewWorld") is MenuEntry and find("WorldsBack") is MenuEntry,"the rows, New world and Back are entries")
	# Delete: only on confirm.
	menu._preview_world(first.world_id)
	menu._confirm_delete()
	check(menu.view=="delete" and menu.orbit!=null and menu.preview.get_parent()==menu.orbit and _ornaments()==1,"the delete confirmation keeps the orbit")
	menu.back()
	check(menu.view=="list" and app.catalogue.list().size()==2,"cancel deletes nothing")
	menu._preview_world(first.world_id)
	menu._confirm_delete()
	menu._delete_selected()
	check(menu.view=="list" and app.catalogue.list().size()==1 and app.catalogue.find(first.world_id)==null,"confirm deletes the selected world only")
	menu.back()
	check(menu.view=="" and find("TitleLogo")!=null and menu.preview.get_parent()==null,"back returns to the title and frees the orbit's planet slot")
	check(app.catalogue.delete(second.world_id).ok,"the test worlds are removed")
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
	print("MENU SCREEN TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _ornaments() -> int:
	return app.menu_items.find_children("*","MenuOrnament",true,false).size()
