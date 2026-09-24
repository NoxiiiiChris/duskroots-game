class_name WorldMenu
extends Node
## World selection, creation, deletion and the loading screen inside the
## menu panel (application shell, local world catalogue). Interim visuals:
## the complete menu redesign (HUD-derived style) follows the logic slices.
##
## Views: list -> new -> element -> (create + load), list -> delete confirm,
## loading -> gameplay or failure (retry/back). Selection only shows a
## preview; nothing is created, loaded or deleted without an explicit button.

const ACCENT := Color("e1c682")
const NOTE_COLOR := Color("c9ceb5")
const ERROR_COLOR := Color("ffb49a")
const ELEMENT_NAMES := {"shadow":"Shadow","light":"Light","flame":"Flame","frost":"Frost","storm":"Storm","nature":"Nature"}
const ELEMENT_LINES := {"shadow":"Quiet, deep and patient.","light":"Clear, warm and steady.","flame":"Bright, quick and fierce.",
	"frost":"Calm, sharp and enduring.","storm":"Restless, loud and swift.","nature":"Rooted, growing and kind."}

var app: Node
var view := ""
var worlds: Array[WorldDescriptor] = []
var selected: WorldDescriptor
var message := ""
var message_is_error := false
var draft_name := ""
var draft_seed := ""
var preview: PlanetPreview
var _progress_label: Label
var _progress_bar: ProgressBar
var _loading: WorldDescriptor

func configure(owner_app: Node) -> void:
	app = owner_app
	name = "WorldMenu"
	preview = PlanetPreview.new()
	preview.name = "PlanetPreview"
	preview.custom_minimum_size = Vector2(210,210)

func is_open() -> bool:
	return view!=""

func close() -> void:
	view = ""
	message = ""
	_loading = null
	_detach_preview()

## Escape / Back: one step up.
func back() -> void:
	match view:
		"list":
			close()
			app.show_menu()
		"new","delete":
			show_list()
		"element":
			show_new()
		"loading":
			app.cancel_load()
		"failed":
			show_list()

func _clear() -> void:
	_detach_preview()
	for child in app.menu_items.get_children():
		app.menu_items.remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_bar = null

func _detach_preview() -> void:
	if preview.get_parent()!=null: preview.get_parent().remove_child(preview)

func _say(text: String, error := false) -> void:
	message = text
	message_is_error = error

func _add_message() -> void:
	if message=="": return
	var line: Label = app.label(message,16,ERROR_COLOR if message_is_error else NOTE_COLOR)
	line.name = "WorldMessage"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.menu_items.add_child(line)

func _format_seed(seed: String) -> String:
	return "Seed "+seed

func show_list(select_id: String = "") -> void:
	view = "list"
	_clear()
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
	app.menu_items.add_child(app.label("WORLDS",20,ACCENT))
	if selected!=null:
		app.menu_items.add_child(preview)
		preview.show_world(selected)
		var caption: Label = app.label("%s · %s" % [selected.display_name,_format_seed(selected.seed)],16,NOTE_COLOR)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		app.menu_items.add_child(caption)
	else:
		preview.clear()
		app.menu_items.add_child(app.label("No worlds yet. Create your first one.",17,NOTE_COLOR))
	var first: Button = null
	for descriptor: WorldDescriptor in worlds:
		var marker := "▶ " if selected!=null and descriptor.world_id==selected.world_id else ""
		var button: Button = app.menu_button(marker+descriptor.display_name,_select.bind(descriptor.world_id))
		button.name = "World_"+descriptor.world_id
		if marker!="": first = button
	for entry: Dictionary in app.catalogue.broken:
		var broken: Button = app.menu_button("Unreadable world (%s)" % str(entry.folder).substr(0,8),func() -> void: pass)
		broken.disabled = true
		broken.tooltip_text = str(entry.reason)
	_add_message()
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	app.menu_items.add_child(actions)
	var play := _in_row(app.menu_button("Play",_play_selected),actions)
	play.name = "PlayWorld"
	play.disabled = selected==null
	var remove := _in_row(app.menu_button("Delete",_confirm_delete),actions)
	remove.name = "DeleteWorld"
	remove.disabled = selected==null
	var create: Button = app.menu_button("New world",show_new)
	create.name = "NewWorld"
	app.menu_button("Back",back).name = "WorldsBack"
	(play if selected!=null else create).grab_focus()
	if first!=null and selected==null: first.grab_focus()
	app.request_pixel_ui_layout()

func _in_row(button: Button, row: HBoxContainer) -> Button:
	app.menu_items.remove_child(button)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	return button

func _select(world_id: String) -> void:
	message = ""
	show_list(world_id)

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

func show_new() -> void:
	view = "new"
	_clear()
	if draft_name=="": draft_name = app.catalogue.default_name()
	app.menu_items.add_child(app.label("NEW WORLD",20,ACCENT))
	app.menu_items.add_child(app.label("Name",16,NOTE_COLOR))
	var name_field := _field(draft_name,"World name")
	name_field.name = "WorldName"
	name_field.max_length = WorldDescriptor.NAME_LIMIT
	name_field.text_changed.connect(func(text: String) -> void: draft_name = text)
	app.menu_items.add_child(app.label("Seed (empty for a random world; numbers or any words)",16,NOTE_COLOR))
	var seed_field := _field(draft_seed,"Random")
	seed_field.name = "WorldSeed"
	seed_field.max_length = 64
	var hint: Label = app.label(_seed_hint(draft_seed),15,NOTE_COLOR)
	hint.name = "SeedHint"
	app.menu_items.add_child(hint)
	seed_field.text_changed.connect(func(text: String) -> void:
		draft_seed = text
		hint.text = _seed_hint(text))
	_add_message()
	app.menu_button("Choose element",_new_next).name = "NewWorldNext"
	app.menu_button("Back",back)
	name_field.grab_focus()
	app.request_pixel_ui_layout()

func _field(text: String, placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.text = text
	field.placeholder_text = placeholder
	field.custom_minimum_size.y = 44
	field.add_theme_font_size_override("font_size",18)
	app.menu_items.add_child(field)
	return field

func _seed_hint(text: String) -> String:
	if text.strip_edges()=="": return "A random seed is chosen once when the world is created."
	var seed := WorldDescriptor.seed_from_input(text)
	if seed=="": return "Numbers must be 0 to 18446744073709551615 without a leading zero or sign."
	return "World seed: "+seed

func _new_next() -> void:
	message = ""
	if WorldDescriptor.clean_display_name(draft_name)=="":
		_say("Please enter a name.",true)
		show_new()
		return
	if draft_seed.strip_edges()!="" and WorldDescriptor.seed_from_input(draft_seed)=="":
		_say("That seed is not valid.",true)
		show_new()
		return
	show_elements(null)

## Element choice for a new world (or a world that never saved).
func show_elements(existing: WorldDescriptor) -> void:
	view = "element"
	_clear()
	app.menu_items.add_child(app.label("CHOOSE YOUR ELEMENT",20,ACCENT))
	app.menu_items.add_child(app.label("It colours your rift and stays with you in this world.",17))
	var first: Button = null
	for element_id: String in Entity.BASE_ELEMENTS:
		var button: Button = app.menu_button("%s · %s" % [ELEMENT_NAMES[element_id],ELEMENT_LINES[element_id]],_choose_element.bind(element_id,existing))
		button.name = "Element_"+element_id
		button.add_theme_color_override("font_color",ElementMatrix.palette(element_id).hud)
		if first==null: first = button
	_add_message()
	app.menu_button("Back",back)
	if first!=null: first.grab_focus()
	app.request_pixel_ui_layout()

func _choose_element(element_id: String, existing: WorldDescriptor) -> void:
	var target := existing
	if target==null:
		var seed := WorldDescriptor.random_seed() if draft_seed.strip_edges()=="" else WorldDescriptor.seed_from_input(draft_seed)
		var created: Dictionary = app.catalogue.create(draft_name,seed)
		if not created.ok:
			_say(str(created.message),true)
			show_elements(null)
			return
		target = created.descriptor
		draft_name = ""
		draft_seed = ""
	selected = target
	app.open_world(target,element_id)

func _confirm_delete() -> void:
	if selected==null: return
	view = "delete"
	_clear()
	app.menu_items.add_child(app.label("DELETE WORLD?",20,ACCENT))
	var text: Label = app.label("\"%s\" will be deleted permanently.\nThis cannot be undone." % selected.display_name,18)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.menu_items.add_child(text)
	app.menu_button("Delete permanently",_delete_selected).name = "ConfirmDelete"
	app.menu_button("Cancel",back).grab_focus()
	app.request_pixel_ui_layout()

func _delete_selected() -> void:
	if selected==null: return
	var result: Dictionary = app.catalogue.delete(selected.world_id)
	_say(str(result.message),not result.ok)
	if result.ok: selected = null
	show_list()

func show_loading(descriptor: WorldDescriptor) -> void:
	view = "loading"
	_loading = descriptor
	_clear()
	app.menu_items.add_child(app.label("PREPARING %s" % descriptor.display_name.to_upper(),20,ACCENT))
	app.menu_items.add_child(preview)
	preview.show_world(descriptor)
	_progress_label = app.label("Opening the world…",16,NOTE_COLOR)
	_progress_label.name = "LoadStatus"
	app.menu_items.add_child(_progress_label)
	_progress_bar = ProgressBar.new()
	_progress_bar.name = "LoadProgress"
	_progress_bar.custom_minimum_size.y = 18
	_progress_bar.show_percentage = false
	_progress_bar.max_value = 1.0
	app.menu_items.add_child(_progress_bar)
	app.menu_button("Cancel",back).name = "CancelLoad"
	app.request_pixel_ui_layout()

func _process(_delta: float) -> void:
	if view!="loading" or _progress_bar==null or app.world_root==null or not app.world_root.has_method("load_progress"): return
	var progress: Dictionary = app.world_root.load_progress()
	var total := maxi(1,int(progress.total))
	_progress_bar.value = float(progress.done)/float(total)
	match str(progress.status):
		"LOADING": _progress_label.text = "Shaping terrain · %d / %d areas" % [progress.done,total]
		"COLLISION_READY": _progress_label.text = "Finding a safe place to start…"
		_: _progress_label.text = "Almost there…"

func show_failed(descriptor: WorldDescriptor, reason: String) -> void:
	view = "failed"
	_clear()
	app.menu_items.add_child(app.label("THE WORLD COULD NOT OPEN",20,ACCENT))
	var text: Label = app.label(reason,17,ERROR_COLOR)
	text.name = "LoadError"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.menu_items.add_child(text)
	if descriptor!=null:
		app.menu_button("Try again",func() -> void: app.open_world(descriptor,"")).name = "RetryLoad"
	app.menu_button("Back to worlds",back).grab_focus()
	app.request_pixel_ui_layout()
