extends SceneTree
## Floating menu screens with the codex look (A4.95), headless on the app:
##   * title: the codex hovers and rocks in its scene (user 2026-10-16)
##     between the logo and the four entries, credits and back; Play hands
##     the book out of the scene, swings it to the front, opens it and fades
##     to the worlds;
##   * the entries are the Runenstein (user 2026-10-25): the lit entry has
##     the menu's one rune stone before it, which glides to a new focus,
##     stands at once on a new screen, keeps clear of the row's diamonds and
##     leaves with resting entries and with entries a fade frees;
##   * the codex is sized by the book one sees (user 2026-10-14): whole
##     physical pixels per book pixel, 1080p 3, 720p 2, 1664 rows 4, 2160p
##     6; the title stands on one axis (user 2026-10-15: logo, book, a row
##     of entries) and its book takes what they leave; on Play the logo and
##     the entries fade and the book glides to the middle;
##   * world list: the planet in its medallion orbit, created / last played /
##     play time of the selected world, a row per world with its own line, a
##     dash where a world has no statistics, the veins pulse on a world change;
##   * the delete confirmation keeps the orbit and deletes only on confirm;
##   * world details in the open codex: both pages, the dates and play time
##     in the codex font, a click on Back closes the book and returns.
##   * a new world on one codex spread: the seed is rolled and shown, typing
##     overrides it, the planet on the page is the seed's; nothing is written
##     before Create; Create writes the world, its planet flies from the page
##     into the loading screen's orbit, whose ring is born round it.
## The loading and pause screens are checked with a real load in
## test_load_job.gd.

const QUIET_FRAMES := 30
## Frames the open clip and the fade may take.
const FADE_WAIT_FRAMES := 600
## The glide is read near its end: at this share of the open clip, within
## this many canvas units of the middle.
const GLIDE_SHARE := 0.97
const GLIDE_SLACK := 2.0
## What the title's logo and entries take beside the book on small and large
## canvases (canvas units), for the scale table.
const STACK_SMALL := 187.0
const STACK_LARGE := 240.0
## The refit check: the book is set this far away first, and frames pass
## before and after the refit.
const REFIT_AWAY := 300.0
const REFIT_FRAMES := 10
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

## Whether the rune stone stands GAP before `entry`'s text on the texel grid,
## centred on it within the texel it lifts.
func _beside(marker: MenuMarker, entry: MenuEntry) -> bool:
	var home := marker.home(entry)
	var text_left := entry.get_global_rect().position.x+entry.text_left()
	return is_equal_approx(marker.position.x,home.x) and absf(marker.position.y-home.y)<=MenuMarker.TEXEL \
		and absf(text_left-marker.get_global_rect().end.x-MenuMarker.GAP)<=MenuMarker.TEXEL \
		and is_zero_approx(fposmod(marker.position.x,MenuMarker.TEXEL))

func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# Earlier runs may have left worlds behind in the test catalogue.
	for old: WorldDescriptor in app.catalogue.list(): app.catalogue.delete(old.world_id)
	# Title.
	check(app.app_state=="title" and find("TitleLogo")!=null,"the title shows the logo")
	check(_ornaments()==0,"the title stands without an ornament (layout Stapel, user 2026-10-15)")
	var names: Array = ["PlayButton","SettingsButton","CreditsButton","QuitButton"]
	check(names.all(func(entry: String) -> bool: return find(entry) is MenuEntry),"the title has its four entries")
	check(find("PlayButton").has_focus(),"Play has the focus")
	var row := find("TitleEntries") as MenuRow
	check(row!=null and row.focused()==find("PlayButton") and row.entries().size()==4
		and row.custom_minimum_size.y>=(find("PlayButton") as Control).get_combined_minimum_size().y+MenuRow.UNDERLINE_ROOM,
		"the entries stand in a row with room for their lines, the focused one lit")
	app.show_credits()
	check(_ornaments()==1 and find("TitleLogo")==null,"the credits replace the title")
	var credits_back := app.get_viewport().gui_get_focus_owner() as MenuEntry
	var title_marker := app.menu.get_node_or_null(String(MenuMarker.NODE_NAME)) as MenuMarker
	check(credits_back!=null and title_marker!=null and title_marker.target()==credits_back and not title_marker.gliding(),"a new screen places the stone at once")
	app.show_menu()
	check(find("TitleLogo")!=null,"back from the credits")
	# The codex hovers and rocks in the title's scene; Play swings it to the front and opens it, then the fade.
	var book := find("TitleBook") as CodexBook
	var scene := TitleScreen.scene_of(app)
	check(book!=null and book.ready_to_show and book.current_clip()==CodexBook.HOVER and book.resting(),"the codex hovers on the title")
	check(scene!=null and scene.holds_book(),"the title's scene holds the book")
	check(book.motion_box.encloses(book.closed_box) and book.motion_box.position.y<book.closed_box.position.y,"the book's motion reaches above the closed book")
	var scales := [CodexScreen.physical_scale(book,Vector2(960,540),2,STACK_SMALL),CodexScreen.physical_scale(book,Vector2(1152,720),3,STACK_LARGE),
		CodexScreen.physical_scale(book,Vector2(960,1664.0/3.0),3,STACK_SMALL),CodexScreen.physical_scale(book,Vector2(960,540),4,STACK_SMALL),
		CodexScreen.physical_scale(book,Vector2(960,540),2),CodexScreen.physical_scale(book,Vector2(1280,720),1),
		CodexScreen.physical_scale(book,Vector2(960,1664.0/3.0),3),CodexScreen.physical_scale(book,Vector2(960,540),4)]
	check(scales==[2,4,3,4,3,2,4,6],"the title book and the codex take the largest whole pixels that fit %s" % [scales])
	for frame in range(QUIET_FRAMES): await process_frame
	var logo_rect := (find("TitleLogo") as Control).get_global_rect()
	var slot_rect := (find("BookSlot") as Control).get_global_rect()
	var row_rect := (find("TitleEntries") as Control).get_global_rect()
	var centres := [logo_rect.get_center().x,slot_rect.get_center().x,row_rect.get_center().x]
	check(logo_rect.end.y<=slot_rect.position.y and slot_rect.end.y<=row_rect.position.y and absf(centres.max()-centres.min())<=1.0,
		"logo, book and entries stand on one axis, one under the other %s" % [centres])
	# The menu's rune stone floats before the lit entry and glides on.
	var marker := app.menu.get_node_or_null(String(MenuMarker.NODE_NAME)) as MenuMarker
	var play_entry := find("PlayButton") as MenuEntry
	var settings_entry := find("SettingsButton") as MenuEntry
	check(marker!=null and marker.visible and marker.target()==play_entry and play_entry.lit() and _beside(marker,play_entry),"the rune stone stands before the lit Play")
	settings_entry.grab_focus()
	check(marker.target()==settings_entry and marker.gliding() and settings_entry.lit() and not play_entry.lit(),"a new focus lights its entry and the stone glides there")
	await create_timer(MenuMarker.GLIDE_SECONDS*2.0).timeout
	await process_frame
	check(not marker.gliding() and _beside(marker,settings_entry),"the glide ends before Settings")
	var between := play_entry.get_global_rect().position.x+play_entry.text_width()+MenuRow.SEPARATION*0.5
	check(marker.get_global_rect().position.x>=between+(MenuRow.SEPARATOR+0.5)*MenuRow.TEXEL,"the stone keeps clear of the diamond between two entries")
	play_entry.grab_focus()
	var stacked := TitleScreen.stacked(app)
	var title_gui := CodexScreen.gui_scale(app)
	var resting := book.rest_box.size
	check(resting.y>=book.closed_box.size.y,"the resting book's room holds all its hover poses")
	var title_scales := [CodexScreen.physical_scale(book,Vector2(960,540),2,STACK_SMALL,resting),CodexScreen.physical_scale(book,Vector2(960,540),4,STACK_SMALL,resting)]
	check(title_scales==[2,4],"the title's hovering book keeps the mockup's size: 2 px per book pixel at 1080p, 4 at 2160 rows %s" % [title_scales])
	check(is_equal_approx(book.pixel_scale,float(CodexScreen.physical_scale(book,app.menu.size,title_gui,stacked,resting))/title_gui),"the title book takes what the logo and the entries leave (%.0f units)" % stacked)
	var gui := CodexScreen.gui_scale(app)
	check(is_equal_approx(book.pixel_scale*gui,roundf(book.pixel_scale*gui)) and book.pixel_scale*gui>=1.0,"a book pixel is a whole number of physical pixels (%.2f)" % (book.pixel_scale*gui))
	# A refit (a changed window) places the book anew and its bob goes on
	# from there (regression of 2026-10-15: an old drift carried it back).
	book.position = Vector2(0,REFIT_AWAY)
	for frame in range(REFIT_FRAMES): await process_frame
	TitleScreen.fit_book(book,app)
	var placed := -Vector2(book.rest_box.position)*book.pixel_scale
	for frame in range(REFIT_FRAMES): await process_frame
	check(absf(book.position.y-placed.y)<=TitleScene.BOOK_BOB*book.pixel_scale+0.001 and is_equal_approx(book.position.x,placed.x),"a refit places the book anew and its bob goes on there (%s, %s)" % [book.position,placed])
	var first: WorldDescriptor = app.catalogue.create("Erdenruh","4821937").descriptor
	var second: WorldDescriptor = app.catalogue.create("Nebelhain","77120458").descriptor
	var stats := WorldStats.new()
	stats.add_play(14.0*3600.0+32.0*60.0)
	check(stats.store(app.catalogue.stats_path(first),NOW)==OK,"the first world gets statistics")
	var opening := book.opening_seconds()
	check(is_equal_approx(opening,book.clip_seconds(CodexBook.OPEN)+book.steps_to_front()*CodexBook.BEAT_SECONDS),"the hovering book swings to its front pose before it opens")
	(find("PlayButton") as MenuEntry).pressed.emit()
	check(not book.resting() and (find("PlayButton") as MenuEntry).disabled and app.world_menu.view=="","Play swings the codex to the front and opens it; the entries rest")
	var pressed_at := [book.current_clip(),book.current_frame()]
	(find("PlayButton") as MenuEntry).pressed.emit()
	check([book.current_clip(),book.current_frame()]==pressed_at,"a second press changes nothing")
	check(not scene.holds_book(),"the scene lets the book go: no more bob")
	var middle := CodexScreen.centred(book,app.menu.size,gui)
	var column: Control = app.menu_target
	await create_timer(opening*GLIDE_SHARE).timeout
	var glided: Vector2 = book.global_position-app.menu.global_position
	check(not marker.visible,"the stone leaves with the resting entries")
	check(glided.distance_to(middle)<=GLIDE_SLACK and is_zero_approx(column.modulate.a) and is_zero_approx((find("TitleLogo") as Control).modulate.a),
		"the logo and the entries fade and the book glides to the middle (%s, %s)" % [glided,middle])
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
	await process_frame
	await process_frame
	var lit_row := app.get_viewport().gui_get_focus_owner() as MenuEntry
	check(lit_row!=null and marker.target()==lit_row and _beside(marker,lit_row),"the stone stands before the world list's lit entry")
	# Details in the open codex.
	menu._preview_world(first.world_id)
	# Through the real fade, which frees the list's entries under the stone.
	(find("WorldDetails") as MenuEntry).pressed.emit()
	for frame in range(FADE_WAIT_FRAMES):
		await process_frame
		if menu.view=="details": break
	var codex: CodexBook = menu.book
	check(menu.view=="details" and codex!=null and find("CodexBook")==codex and codex.current_clip()==CodexBook.OPEN,"the details open the codex")
	codex.advance(2.0)
	await process_frame
	check(codex.at_rest() and codex.active_side()==CodexBook.Side.RIGHT,"the open codex hands the keys to its right page")
	check(not marker.visible and marker.target()==null,"the stone lets go of the entries the fade freed (regression 2026-10-25)")
	check(is_equal_approx(codex.pixel_scale*gui,CodexScreen.physical_scale(codex,app.menu.size,gui)) and codex.position.is_equal_approx(CodexScreen.centred(codex,app.menu.size,gui)),
		"the open codex takes the same whole pixels and stands in the middle")
	var left_page := codex.content(CodexBook.Side.LEFT) as CodexPage
	var right_page := codex.content(CodexBook.Side.RIGHT) as CodexPage
	check(left_page!=null and right_page!=null and left_page.size==Vector2(codex.page_size),"both pages fill their viewports")
	var play_time := right_page.find_child("DetailsPlayTime",true,false) as Label
	check(play_time!=null and play_time.text=="14 h 32 min" and play_time.get_theme_font("font")==DuskrootTypography.CODEX,"the entry shows the play time in the codex font")
	check((right_page.find_child("DetailsPlay",true,false) as Button).has_focus(),"Play has the focus on the right page")
	check(WorldPages.runes("AB C").length()==4 and WorldPages.runes("AB C")[2]==" " and DuskrootTypography.CODEX.has_char(WorldPages.runes("A").unicode_at(0)),"traces are set in the rune script")
	var planet := left_page.find_child("DetailsPlanet",true,false) as InkPlanet
	check(planet!=null and planet.preview.pixels==InkPlanet.DEFAULT_PIXELS and planet.preview.viewport.size==Vector2i.ONE*InkPlanet.DEFAULT_PIXELS,"the page's planet renders at its own resolution")
	# A click on Back (left page) closes the book and returns to the list.
	var back_button := left_page.find_child("DetailsBack",true,false) as Button
	var at := Vector2(codex.rest_rect(CodexBook.Side.LEFT).position)+back_button.get_global_rect().get_center()
	for pressed: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at*float(codex.pixel_scale)
		codex._gui_input(click)
	check(codex.current_clip()==CodexBook.CLOSE,"Back on the page closes the codex")
	for frame in range(FADE_WAIT_FRAMES):
		await process_frame
		if menu.view=="list": break
	check(menu.view=="list" and find("CodexBook")==null and menu.book==null,"the closed codex fades back to the list")
	for frame in range(FADE_WAIT_FRAMES):
		await process_frame
		if app.menu.find_child("FadeVeil",true,false)==null: break
	# A new world on one spread.
	var before: int = app.catalogue.list().size()
	menu.show_new()
	codex = menu.book
	check(menu.view=="new" and codex!=null,"the new world opens the codex")
	codex.advance(2.0)
	await process_frame
	left_page = codex.content(CodexBook.Side.LEFT) as CodexPage
	var choice_page := codex.content(CodexBook.Side.RIGHT) as ElementChoicePage
	check(left_page.column.get_combined_minimum_size().y<=codex.page_size.y-CodexPage.MARGIN_TOP-CodexPage.MARGIN_BOTTOM,"the new world's left page fits its sheet")
	var rolled: String = menu._rolled_seed
	var hint := left_page.find_child("SeedHint",true,false) as Label
	check(rolled!="" and menu.draft_seed_value()==rolled and hint.text=="Rolled: "+rolled,"the seed is rolled and shown when the page opens")
	var page_planet := left_page.find_child("NewPlanet",true,false) as InkPlanet
	check(page_planet!=null and page_planet.preview==menu.preview and menu.preview.parameters==PlanetPreview.parameters_for(WorldDescriptor.create("Any",rolled)),"the page shows the planet of the rolled seed")
	var seed_field := left_page.find_child("WorldSeed",true,false) as LineEdit
	seed_field.text = "90210"
	seed_field.text_changed.emit("90210")
	check(menu.draft_seed_value()=="90210" and hint.text=="World seed: 90210" and menu.preview.parameters==PlanetPreview.parameters_for(WorldDescriptor.create("Any","90210")),"a typed seed overrides the rolled one, planet included")
	(left_page.find_child("RollSeed",true,false) as Button).pressed.emit()
	check(seed_field.text=="" and menu._rolled_seed!=rolled and menu.draft_seed_value()==menu._rolled_seed,"rolling again replaces the seed and clears the field")
	check(codex.active_side()==CodexBook.Side.LEFT and (left_page.find_child("WorldName",true,false) as LineEdit).has_focus(),"the name field has the focus first")
	(choice_page.find_child("Element_frost",true,false) as Button).pressed.emit()
	check(choice_page.element=="frost" and choice_page.core.colour==ElementMatrix.palette("frost").hud and (choice_page.find_child("Element_frost",true,false) as CodexPage.InkSymbol).marked and choice_page.core.symbol==ElementSymbols.texture("frost",ElementSymbols.STYLE_ELEMENT,ElementSymbols.SIZE_SMALL) and (choice_page.find_child("ElementName",true,false) as Label).text=="Frost","choosing an element colours the Rissgeflecht core and shows its symbol and name")
	check(choice_page.column.get_combined_minimum_size().y<=codex.page_size.y-CodexPage.MARGIN_TOP-CodexPage.MARGIN_BOTTOM,"the element page fits its sheet")
	# A draft problem writes nothing.
	var name_field := left_page.find_child("WorldName",true,false) as LineEdit
	name_field.text = "   "
	name_field.text_changed.emit("   ")
	(choice_page.find_child("ElementConfirm",true,false) as Button).pressed.emit()
	check(menu.view=="new" and app.catalogue.list().size()==before and hint.text==DuskrootLocale.t("NEW_WORLD_NAME_MISSING"),"a missing name is told on the page and nothing is written")
	name_field.text = "Frostquell"
	name_field.text_changed.emit("Frostquell")
	seed_field.text = "77"
	seed_field.text_changed.emit("77")
	check(app.catalogue.list().size()==before and app.world_root==null,"nothing is written before Create")
	# Create: the world is written, its planet flies into the loading screen.
	(choice_page.find_child("ElementConfirm",true,false) as Button).pressed.emit()
	var made: WorldDescriptor = menu.selected
	check(app.catalogue.list().size()==before+1 and made!=null and made.display_name=="Frostquell" and made.seed=="77","Create writes the world with the seed in effect")
	check(menu.view=="loading" and menu.flight!=null and menu.preview.get_parent()==menu.flight and app.load_job!=null,"the planet lifts off the page while the load runs")
	var waiting: LoadingScreen = menu.loading_screen
	check(waiting!=null and waiting.orbit.current_mode()==MedallionOrbit.Mode.BIRTH and is_zero_approx(float(waiting.orbit.state().birth)) and is_zero_approx(waiting.status.modulate.a),"the loading screen waits for its planet, the ring unborn")
	check(menu.closing_book!=null and menu.closing_book.get_parent()==app.menu,"the codex shuts over the loading screen")
	for frame in range(FADE_WAIT_FRAMES):
		await process_frame
		if menu.flight==null: break
	check(menu.flight==null and menu.preview.get_parent()==waiting.orbit and Rect2(menu.preview.position,menu.preview.size)==waiting.orbit.planet_rect(),"the planet lands in the loading screen's orbit")
	check(menu.closing_book==null and app.menu.find_child("CodexHolder",true,false)==null,"the shut codex is gone")
	waiting.orbit.advance(MedallionOrbit.BIRTH_SECONDS+0.2)
	check(waiting.orbit.current_mode()==MedallionOrbit.Mode.CIRCLING,"the ring was born round the planet")
	app.cancel_load()
	check(menu.view=="list" and app.world_root==null and menu.flight==null,"cancel returns to the list")
	check(app.catalogue.delete(made.world_id).ok,"the created world is removed again")
	menu.show_list()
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
