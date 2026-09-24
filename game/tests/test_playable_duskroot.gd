extends SceneTree

const Saves = preload("res://scripts/persistence/save_system.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: "+description)
	else:
		failures += 1
		push_error("FAIL: "+description)

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	await create_timer(0.20).timeout

func button_named(parent: Node, text: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text==text:
			return child
		var result := button_named(child,text)
		if result!=null:
			return result
	return null

func run() -> void:
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await frames(3)
	var folder := "user://test_runs/clean_ui_"+Crypto.new().generate_random_bytes(6).hex_encode()
	var path := folder+"/duskroot.json"
	app.session.saver = Saves.new(path)
	app.show_menu()
	var start := button_named(app.menu,"Start Duskroot")
	check(start!=null,"Title offers start for an isolated unsaved session")
	start.pressed.emit()
	await frames(2)
	# A new game first asks for the element (ENTITY-002), then starts.
	check(not app.started and app.menu_items.has_node("Element_storm"),"Start asks for the player's element first")
	app.menu_items.get_node("Element_storm").pressed.emit()
	await frames(2)
	check(app.started and app.session.save_enabled,"Start enters a save-enabled session")
	check(app.session.world.player_entity("local").primary_element=="storm","The chosen element is stored with the new character")
	app.session.time_frozen = true
	app.session.world.state.minute = 1140
	await create_timer(0.2).timeout
	check(app.flashlight.cone.visible and app.flashlight.current_intensity>0.1,"Clean-world night enables preserved flashlight")
	app.session.world.state.minute = 720
	for removed: String in ["inventory","tool_hoe","tool_seeds","tool_water","tool_harvest","cycle_seed","rest"]:
		check(not InputMap.has_action(removed),"Removed action cannot be dispatched: "+removed)
	var unchanged: Dictionary = app.session.world.state.duplicate(true)
	await press("interact")
	check(app.session.world.state==unchanged,"No invisible interaction changes state")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	Input.parse_input_event(key)
	await frames(3)
	check(app.player.controls_enabled and not app.menu_open and app.hud.visible,"Unbound I key cannot open a removed modal or suppress HUD")
	await press("menu")
	check(app.menu_open and not app.player.controls_enabled,"Escape opens preserved pause menu")
	await press("menu")
	check(not app.menu_open and app.player.controls_enabled,"Escape resumes clean-world controls")
	await press("save_session")
	check(FileAccess.file_exists(path) and app.session.saver.load_game().ok,"F5 writes only the explicitly isolated verified save")
	app.session.world.state.minute = 800
	app.session.load_session()
	await frames(3)
	check(app.session.world.state.minute==720,"Load restores isolated clock state")
	app.show_menu()
	check(button_named(app.menu,"Load last Duskroot session")!=null and button_named(app.menu,"Save & quit")!=null,"Saved-session menu retains load/save choices")
	var committed := FileAccess.get_file_as_string(path)
	app.session.start_session()
	check(not app.session.save_enabled and not app.session.save_session() and FileAccess.get_file_as_string(path)==committed,"Starting a local session cannot overwrite existing save")
	for suffix: String in ["",".tmp",".bak1",".bak2",".bak1.tmp",".bak2.tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("PLAYABLE DUSKROOT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
