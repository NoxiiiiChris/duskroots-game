class_name WorldMenu
extends Node
## World selection, creation, deletion and the loading screen as floating
## screens in space (menu redesign 2026-09-24, mockup variant A; codex look
## A4.95: the planet sits in the medallion orbit, the list shows when a world
## was last played and for how long).
##
## Views: list -> new -> element -> (create + load), list -> details (in the
## open codex), list -> delete confirm, loading -> gameplay or failure
## (retry/back). Focusing a world only swaps
## the floating planet; nothing is created, loaded or deleted without an
## explicit entry (Enter / click / the Delete key opens the confirmation).

var app: Node
var view := ""
var worlds: Array[WorldDescriptor] = []
var selected: WorldDescriptor
var message := ""
var message_is_error := false
var draft_name := ""
var draft_seed := ""
var draft_element := ""
## The seed rolled for the new-world page; a typed seed overrides it.
var _rolled_seed := ""
## The new world's planet on its way to the loading screen, and the shut
## codex that stays over the screen until then.
var flight: PlanetFlight
var closing_book: Control
var preview: PlanetPreview
## The medallion orbit round the planet of the screen that shows one.
var orbit: MedallionOrbit
var loading_screen: LoadingScreen
## The open codex of the views that live in it (details).
var book: CodexBook
var _planet_holder: Control
var _world_caption: Label
var _world_seed: Label
var _world_info: Label
var _loading: WorldDescriptor
## Planet pixel sizes: whole multiples keep the 100 px planet crisp.
const PLANET_SCALE_LARGE := 3
const PLANET_SCALE_SMALL := 2
## Canvas height from which the large planet fits.
const LARGE_CANVAS_HEIGHT := 700.0
const THUMB_PIXELS := 36
const ORNAMENT_WIDTH := 300
const ROW_NOTE_SIZE := 12
const INFO_SIZE := 13
## The orbit drifts a little slower and wider than the bare planet did.
const ORBIT_FLOAT_PIXELS := 4.0
const ORBIT_FLOAT_SECONDS := 3.0
## Name of the descriptor that only shows a draft's planet (never stored).
const DRAFT_NAME := "Preview"
## The shut codex fades this long once the new world's planet has left it.
const CLOSED_BOOK_FADE_SECONDS := 0.4

func configure(owner_app: Node) -> void:
	app = owner_app
	name = "WorldMenu"
	preview = PlanetPreview.new()
	preview.name = "PlanetPreview"

## The preview lives outside the tree whenever no world screen shows it, so
## the menu frees it itself (else its SubViewport leaks at exit).
func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(preview) and preview.get_parent()==null:
		preview.free()

func is_open() -> bool:
	return view!=""

func close() -> void:
	# A finished loading screen leaves with the menus (it would keep animating
	# behind the game otherwise).
	var was_loading := view=="loading"
	view = ""
	message = ""
	_loading = null
	_end_flight()
	_detach_preview()
	if was_loading:
		MenuLayout.clear(app.menu_items)
		orbit = null
		loading_screen = null

## Escape / Back: one step up.
func back() -> void:
	match view:
		"list":
			close()
			app.show_menu()
		"delete":
			show_list()
		"new","details":
			CodexScreen.leave(app,book,show_list)
		"element":
			CodexScreen.leave(app,book,show_list)
		"loading":
			app.cancel_load()
		"failed":
			show_list()

func _t(key: String) -> String:
	return DuskrootLocale.t(key)

func _begin_view(name_of_view: String) -> void:
	view = name_of_view
	# A flight carries the planet into the loading screen; everything else ends it.
	if name_of_view!="loading": _end_flight()
	if flight==null: _detach_preview()
	MenuLayout.clear(app.menu_items)
	orbit = null
	loading_screen = null
	book = null

func _detach_preview() -> void:
	if preview.get_parent()!=null: preview.get_parent().remove_child(preview)

func _say(text: String, error := false) -> void:
	message = text
	message_is_error = error

func _add_message(parent: Control) -> void:
	if message=="": return
	var line := MenuStyle.note(message,MenuStyle.NOTE_SIZE+1,MenuStyle.ERROR if message_is_error else MenuStyle.IDLE)
	line.name = "WorldMessage"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(line)

func _centred(parent: Control, text: String, size: int, colour: Color) -> Label:
	var line := MenuStyle.note(text,size,colour)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if size>=MenuStyle.TITLE_SIZE: line.add_theme_font_override("font",MenuStyle.Typography.SCREEN_BOLD)
	parent.add_child(line)
	return line

## Screen pixels per planet pixel: the large planet where it fits.
func _planet_scale() -> int:
	return PLANET_SCALE_LARGE if app.menu.size.y>=LARGE_CANVAS_HEIGHT else PLANET_SCALE_SMALL

## The floating planet in its medallion orbit, inside a holder so it can
## drift freely.
func _floating_planet(parent: Control, descriptor: WorldDescriptor) -> void:
	orbit = MedallionOrbit.new()
	orbit.name = "PlanetOrbit"
	orbit.pixel_scale = _planet_scale()
	var side := orbit.custom_minimum_size.x
	_planet_holder = Control.new()
	_planet_holder.name = "PlanetHolder"
	_planet_holder.custom_minimum_size = Vector2(side,side+ORBIT_FLOAT_PIXELS*2.0)
	_planet_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_planet_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_planet_holder)
	orbit.position = Vector2(0,ORBIT_FLOAT_PIXELS)
	_planet_holder.add_child(orbit)
	orbit.hold(preview)
	preview.show_world(descriptor)
	@warning_ignore("return_value_discarded")
	MenuLayout.float_gently(orbit,ORBIT_FLOAT_PIXELS,ORBIT_FLOAT_SECONDS)

func show_list(select_id: String = "") -> void:
	_begin_view("list")
	worlds = app.catalogue.list()
	if select_id!="":
		selected = null
		for descriptor: WorldDescriptor in worlds:
			if descriptor.world_id==select_id: selected = descriptor
	elif selected!=null:
		var still: WorldDescriptor = null
		for descriptor: WorldDescriptor in worlds:
			if descriptor.world_id==selected.world_id: still = descriptor
		selected = still
	if selected==null and not worlds.is_empty(): selected = worlds[0]
	var halves := MenuLayout.split(app.menu_items)
	var left: VBoxContainer = halves[0]
	var right: VBoxContainer = halves[1]
	# Left: the selected world floating in space, with its actions.
	if selected!=null:
		_floating_planet(left,selected)
		_world_caption = _centred(left,selected.display_name,MenuStyle.TITLE_SIZE,MenuStyle.ACCENT)
		_world_caption.name = "WorldCaption"
		_world_seed = _centred(left,_t("WORLD_SEED") % selected.seed,MenuStyle.NOTE_SIZE,MenuStyle.DIM)
		_world_info = _centred(left,WorldInfoText.full_line(selected,app.catalogue.stats(selected)),INFO_SIZE,MenuStyle.DIM)
		_world_info.name = "WorldInfo"
	else:
		preview.clear()
		_centred(left,_t("WORLDS_EMPTY"),MenuStyle.SMALL_SIZE,MenuStyle.IDLE)
	var actions := MenuLayout.row(left)
	var play := MenuLayout.entry(actions,_t("WORLD_PLAY"),_play_selected,MenuStyle.SMALL_SIZE+2)
	play.name = "PlayWorld"
	play.disabled = selected==null
	var details := MenuLayout.entry(actions,_t("WORLD_DETAILS"),func() -> void: MenuLayout.fade_through(app.menu,show_details),MenuStyle.SMALL_SIZE+2)
	details.name = "WorldDetails"
	details.disabled = selected==null
	var remove := MenuLayout.entry(actions,_t("WORLD_DELETE"),_confirm_delete,MenuStyle.SMALL_SIZE+2)
	remove.name = "DeleteWorld"
	remove.disabled = selected==null
	_add_message(left)
	# Right: the list, each world with its own small planet.
	right.add_child(MenuStyle.heading(_t("WORLDS_HEADING")))
	var ornament := MenuOrnament.new(ORNAMENT_WIDTH)
	ornament.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.add_child(ornament)
	var focus_target: Control = null
	for descriptor: WorldDescriptor in worlds:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation",36)
		right.add_child(line)
		var thumb := PlanetPreview.new()
		thumb.custom_minimum_size = Vector2(THUMB_PIXELS,THUMB_PIXELS)
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(thumb)
		thumb.show_world(descriptor)
		thumb.freeze_after()
		# Name, and below it when it was last played and for how long.
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation",0)
		line.add_child(texts)
		var entry := MenuLayout.entry(texts,descriptor.display_name,_play.bind(descriptor.world_id))
		entry.name = "World_"+descriptor.world_id
		entry.focus_entered.connect(_preview_world.bind(descriptor.world_id))
		var played := MenuStyle.note(WorldInfoText.short_line(app.catalogue.stats(descriptor)),ROW_NOTE_SIZE,MenuStyle.DIM)
		played.name = "Played_"+descriptor.world_id
		texts.add_child(played)
		if selected!=null and descriptor.world_id==selected.world_id: focus_target = entry
	for entry: Dictionary in app.catalogue.broken:
		var broken := MenuStyle.note(_t("WORLD_UNREADABLE") % str(entry.folder).substr(0,8),MenuStyle.SMALL_SIZE,MenuStyle.DISABLED)
		broken.tooltip_text = str(entry.reason)
		right.add_child(broken)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	right.add_child(gap)
	var create := MenuLayout.entry(right,_t("WORLD_NEW"),show_new)
	create.name = "NewWorld"
	MenuLayout.entry(right,_t("COMMON_BACK"),back).name = "WorldsBack"
	MenuLayout.hints(app.menu_items,HintLine.worlds())
	(focus_target if focus_target!=null else create).grab_focus()
	app.request_pixel_ui_layout()

## Focus only swaps the floating planet and caption (no rebuild).
func _preview_world(world_id: String) -> void:
	for descriptor: WorldDescriptor in worlds:
		if descriptor.world_id!=world_id: continue
		if selected!=null and selected.world_id==world_id: return
		selected = descriptor
		message = ""
		preview.show_world(descriptor)
		# The veins brighten briefly when another world takes the orbit.
		if orbit!=null and is_instance_valid(orbit): orbit.pulse()
		if _world_caption!=null and is_instance_valid(_world_caption): _world_caption.text = descriptor.display_name
		if _world_seed!=null and is_instance_valid(_world_seed): _world_seed.text = _t("WORLD_SEED") % descriptor.seed
		if _world_info!=null and is_instance_valid(_world_info): _world_info.text = WorldInfoText.full_line(descriptor,app.catalogue.stats(descriptor))

func _unhandled_input(event: InputEvent) -> void:
	if view=="list" and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_DELETE and selected!=null:
		get_viewport().set_input_as_handled()
		_confirm_delete()

func _select(world_id: String) -> void:
	message = ""
	show_list(world_id)

func _play(world_id: String) -> void:
	_preview_world(world_id)
	_play_selected()

func _play_selected() -> void:
	if selected==null: return
	if not _has_save(selected):
		# A world whose first save never completed still needs its element.
		draft_name = selected.display_name
		show_elements(selected)
		return
	app.open_world(selected,"")

func _has_save(descriptor: WorldDescriptor) -> bool:
	return FileAccess.file_exists(app.catalogue.save_path(descriptor)) or FileAccess.file_exists(app.catalogue.save_path(descriptor)+".bak1")

## The selected world's page in the open codex (chapter Chronik).
func show_details() -> void:
	if selected==null or view!="list": return
	var world := selected
	_begin_view("details")
	var left := WorldPages.details_left(world,back)
	var right := WorldPages.details_right(world,app.catalogue.stats(world),func() -> void: CodexScreen.leave(app,book,_play_selected))
	book = CodexScreen.open(app,left,right,HintLine.menu())
	# Without the codex export the list stays the way to a world.
	if book==null: show_list()

## A new world on one codex spread: name, seed and the seed's live planet on
## the left, the element as the Rissgeflecht core on the right. The seed is
## rolled when the page opens (typing overrides it, "roll again" replaces
## it), so the planet shown is the world to come. Nothing is written before
## the player creates the world.
func show_new() -> void:
	_begin_view("new")
	if draft_name=="": draft_name = app.catalogue.default_name(_t("WORLD_DEFAULT_NAME"))
	if _rolled_seed=="": _rolled_seed = WorldDescriptor.random_seed()
	var left := WorldPages.new_world_left(draft_name,draft_seed,_seed_hint(draft_seed),preview,
		{"name_changed":func(text: String) -> void: draft_name = text,"seed_changed":_seed_typed,"roll":_roll_seed,"back":back})
	var right := ElementChoicePage.new(_t("NEW_WORLD_ELEMENT"),_t("NEW_WORLD_CREATE"),draft_element)
	right.confirmed.connect(_create_world)
	book = CodexScreen.open(app,left,right,HintLine.menu(),CodexBook.Side.LEFT)
	if book==null:
		show_list()
		return
	_show_draft_planet()

## The seed in effect: the typed one when it is valid, else the rolled one.
func draft_seed_value() -> String:
	var typed := WorldDescriptor.seed_from_input(draft_seed) if draft_seed.strip_edges()!="" else ""
	return typed if typed!="" else _rolled_seed

func _seed_hint(text: String) -> String:
	if text.strip_edges()=="": return _t("SEED_HINT_ROLLED") % _rolled_seed
	var seed := WorldDescriptor.seed_from_input(text)
	if seed=="": return _t("SEED_HINT_INVALID")
	return _t("SEED_HINT_VALUE") % seed

func _seed_typed(text: String) -> void:
	draft_seed = text
	_refresh_draft()

func _roll_seed() -> void:
	_rolled_seed = WorldDescriptor.random_seed()
	draft_seed = ""
	var field := _page_node(CodexBook.Side.LEFT,"WorldSeed") as LineEdit
	if field!=null: field.text = ""
	_refresh_draft()

func _refresh_draft() -> void:
	var hint := _page_node(CodexBook.Side.LEFT,"SeedHint") as Label
	if hint!=null:
		hint.text = _seed_hint(draft_seed)
		hint.add_theme_color_override("font_color",CodexPage.INK_DIM)
	_show_draft_planet()

## The planet of the seed in effect, from a descriptor that is never stored.
func _show_draft_planet() -> void:
	var draft := WorldDescriptor.create(DRAFT_NAME,draft_seed_value())
	if draft!=null and preview.is_inside_tree(): preview.show_world(draft)

func _page_node(side: int, node_name: String) -> Node:
	if book==null or not is_instance_valid(book): return null
	var page := book.content(side)
	return page.find_child(node_name,true,false) if page!=null else null

## A problem with the draft, in red where the seed hint stands.
func _page_error(text: String) -> void:
	var hint := _page_node(CodexBook.Side.LEFT,"SeedHint") as Label
	if hint!=null:
		hint.text = text
		hint.add_theme_color_override("font_color",CodexPage.INK_RED)
	app.audio.play(&"sfx_ui_error")

## Create: only now the world is written. Its planet lifts off the page and
## flies to the loading screen while the codex closes; the load, started at
## once, runs underneath.
func _create_world(element_id: String) -> void:
	if view!="new" or flight!=null or book==null or not book.at_rest(): return
	draft_element = element_id
	if WorldDescriptor.clean_display_name(draft_name)=="":
		_page_error(_t("NEW_WORLD_NAME_MISSING"))
		return
	if draft_seed.strip_edges()!="" and WorldDescriptor.seed_from_input(draft_seed)=="":
		_page_error(_t("NEW_WORLD_SEED_INVALID"))
		return
	var created: Dictionary = app.catalogue.create(draft_name,draft_seed_value())
	if not created.ok:
		_page_error(str(created.message))
		return
	draft_name = ""
	draft_seed = ""
	_rolled_seed = ""
	selected = created.descriptor
	_take_off(created.descriptor,element_id)

func _take_off(target: WorldDescriptor, element_id: String) -> void:
	var planet := _page_node(CodexBook.Side.LEFT,"NewPlanet") as InkPlanet
	if planet==null or planet.preview!=preview:
		app.open_world(target,element_id)
		return
	# Where the planet sits on the screen right now, in the menu's coordinates.
	var page_at := Vector2(book.rest_rect(CodexBook.Side.LEFT).position)+planet.global_position+planet.planet_rect().position
	var from := Rect2(book.global_position+page_at*book.pixel_scale-app.menu.global_position,planet.planet_rect().size*book.pixel_scale)
	# The codex stays over the loading screen until it has shut.
	closing_book = book.get_parent() as Control
	app.menu_items.remove_child(closing_book)
	app.menu.add_child(closing_book)
	planet.release()
	flight = PlanetFlight.start(app.menu,preview,from)
	var closing := book
	if not app.open_world(target,element_id): return
	closing.close(_fade_closing_book)
	# The loading screen below has to be laid out before the target is known.
	await get_tree().process_frame
	if flight==null or loading_screen==null or not is_instance_valid(loading_screen):
		_end_flight()
		return
	flight.landed.connect(_landed)
	flight.fly_to(loading_screen.planet_rect_in(app.menu))

func _landed() -> void:
	if flight==null: return
	var planet := flight.release()
	flight = null
	if loading_screen!=null and is_instance_valid(loading_screen): loading_screen.planet_arrived(planet)
	_drop_closing_book()

## The shut codex fades while the planet still grows, so it never shows
## from under the landed planet.
func _fade_closing_book() -> void:
	if closing_book==null or not is_instance_valid(closing_book): return
	if flight==null:
		_drop_closing_book()
		return
	closing_book.create_tween().tween_property(closing_book,"modulate:a",0.0,CLOSED_BOOK_FADE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _drop_closing_book() -> void:
	# The shut codex leaves when the planet has landed (or the flight ended).
	if flight!=null or closing_book==null: return
	if is_instance_valid(closing_book): closing_book.queue_free()
	closing_book = null

## Ends a flight early (cancel, a failed load): the planet returns to the menu.
func _end_flight() -> void:
	if flight!=null and is_instance_valid(flight): flight.release()
	flight = null
	_drop_closing_book()

## Element choice for a world that has none yet (its first save never
## completed): the codex with the world on the left.
func show_elements(existing: WorldDescriptor) -> void:
	_begin_view("element")
	var left := WorldPages.element_left(existing,back)
	var right := ElementChoicePage.new(_t("NEW_WORLD_ELEMENT"),_t("WORLD_PLAY"),draft_element)
	right.confirmed.connect(func(element_id: String) -> void:
		CodexScreen.leave(app,book,func() -> void: app.open_world(existing,element_id)))
	book = CodexScreen.open(app,left,right,HintLine.menu())
	if book==null: show_list()

func _confirm_delete() -> void:
	if selected==null: return
	_begin_view("delete")
	var column := MenuLayout.column(app.menu_items,440,12)
	var heading := MenuStyle.heading(_t("DELETE_HEADING"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	column.add_child(MenuOrnament.new(ORNAMENT_WIDTH))
	_floating_planet(column,selected)
	_centred(column,_t("DELETE_BODY") % selected.display_name,MenuStyle.SMALL_SIZE,MenuStyle.IDLE)
	var confirm := MenuLayout.entry(column,_t("DELETE_CONFIRM"),_delete_selected)
	confirm.name = "ConfirmDelete"
	confirm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	confirm.tint(MenuStyle.ERROR.darkened(0.2),MenuStyle.ERROR)
	var cancel := MenuLayout.entry(column,_t("COMMON_CANCEL"),back)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	MenuLayout.hints(app.menu_items,HintLine.menu())
	cancel.grab_focus()
	app.request_pixel_ui_layout()

func _delete_selected() -> void:
	if selected==null: return
	var result: Dictionary = app.catalogue.delete(selected.world_id)
	_say(_t("DELETE_DONE") if result.ok else str(result.message),not result.ok)
	if result.ok: selected = null
	show_list()

func show_loading(descriptor: WorldDescriptor) -> void:
	_begin_view("loading")
	_loading = descriptor
	# A new world's planet is still flying in: the screen waits for it.
	var flown := flight!=null
	if not flown: preview.show_world(descriptor)
	loading_screen = LoadingScreen.open(app.menu_items,descriptor.display_name,null if flown else preview,app.load_job,_planet_scale(),back)
	MenuLayout.hints(app.menu_items,HintLine.loading())
	loading_screen.cancel.grab_focus()
	app.request_pixel_ui_layout()

func show_failed(descriptor: WorldDescriptor, reason: String) -> void:
	_begin_view("failed")
	var column := MenuLayout.column(app.menu_items,460,12)
	var heading := MenuStyle.heading(_t("LOAD_FAILED_HEADING"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var text := _centred(column,reason,MenuStyle.SMALL_SIZE,MenuStyle.ERROR)
	text.name = "LoadError"
	if descriptor!=null:
		var retry := MenuLayout.entry(column,_t("LOAD_RETRY"),func() -> void: app.open_world(descriptor,""))
		retry.name = "RetryLoad"
		retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back_entry := MenuLayout.entry(column,_t("LOAD_BACK"),back)
	back_entry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_entry.grab_focus()
	MenuLayout.hints(app.menu_items,HintLine.menu())
	app.request_pixel_ui_layout()
