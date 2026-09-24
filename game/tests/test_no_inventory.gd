extends SceneTree

const Schema = preload("res://scripts/gameplay/save_schema.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func source_files(path: String) -> Array[String]:
	var files: Array[String] = []
	for name in DirAccess.get_files_at(path):
		if name.get_extension() in ["gd","tscn","tres","godot"]:
			files.append(path.path_join(name))
	for name in DirAccess.get_directories_at(path):
		files.append_array(source_files(path.path_join(name)))
	return files

func nodes(node: Node) -> Array[Node]:
	var result: Array[Node] = [node]
	for child in node.get_children():
		result.append_array(nodes(child))
	return result

func run() -> void:
	var forbidden := RegEx.new()
	forbidden.compile("(?i)\\b(inventory|bag|satchel|deposit|withdraw|storage_revision|shared_storage|bag_slots|storage_slots)\\b")
	var findings: Array[String] = []
	var sources := source_files("res://scripts")+source_files("res://scenes")
	sources.append("res://project.godot")
	for source: String in sources:
		if forbidden.search(FileAccess.get_file_as_string(source))!=null:
			findings.append(source)
	check(findings.is_empty(),"Forbidden runtime source references absent: "+str(findings))
	for path: String in ["scripts/gameplay/inventory_system.gd","scripts/gameplay/farming_system.gd","scripts/presentation/duskroot_asset_catalog.gd","data/farming.json"]:
		check(not FileAccess.file_exists("res://"+path),"Retired implementation absent: "+path)
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.begin()
	var start_deadline := Time.get_ticks_msec()+20000
	while not app.started and Time.get_ticks_msec()<start_deadline: await physics_frame
	app.session.time_frozen = true
	for i in range(4):
		await process_frame
	for action: String in ["inventory","tool_hoe","tool_seeds","tool_water","tool_harvest","cycle_seed","rest"]:
		check(not InputMap.has_action(action),"Input action absent: "+action)
	for method: String in ["open_bag","close_bag","build_inventory","refresh_bag","item_icon","transfer_item","act"]:
		check(not app.session.has_method(method),"Retired session API absent: "+method)
	findings.clear()
	for node in nodes(app):
		if forbidden.search(str(node.name))!=null or (node is Label and forbidden.search(node.text)!=null):
			findings.append(str(node.get_path()))
	check(findings.is_empty(),"Scene/UI contains no retired modal names or labels: "+str(findings))
	for field: String in ["inventory","storage","storage_revision","plots","slots","stacks"]:
		var invalid: Dictionary = app.session.world.state.duplicate(true)
		invalid[field] = {}
		check(not Schema.validate(invalid),"Strict world schema rejects removed field: "+field)
		invalid = app.session.world.state.duplicate(true)
		invalid.players.local[field] = {}
		check(not Schema.validate(invalid),"Strict player schema rejects removed field: "+field)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	check(app.hud.visible and app.player.controls_enabled and not app.menu_open,"Physical I has no modal or movement effect")
	print("NO INVENTORY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
