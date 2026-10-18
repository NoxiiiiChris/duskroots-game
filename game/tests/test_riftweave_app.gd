extends SceneTree
## The Rissgeflecht wired into the app (user decisions 2026-10-15), on the real
## main scene without a world: K opens it, the HUD and the tool layer hide
## and come back, no play key reaches the world behind it (F would open the
## fusion panel), Esc closes it before any menu, and a menu closes it.

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _action(action: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event

func run() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(app.riftweave is RiftweaveScreen and not app.riftweave.is_open() and not app.riftweave.is_processing(),"the app holds the screen, closed and at rest")
	check(app.riftweave_layer.layer>app.tool_layer.layer and app.riftweave_layer.layer<120,"its layer lies between the tool's and the HUD's")
	# Play without a world: only what the wiring touches (a body outside the tree).
	var body: CharacterBody3D = load("res://scripts/gameplay/player.gd").new()
	app.player = body
	app.started = true
	app.menu_open = false
	app.player.stillness.free_input()
	app.hud.show()
	app.tool_layer.show()
	app._unhandled_input(_action("riftweave"))
	check(app.riftweave.is_open() and not app.hud.visible and not app.tool_layer.visible,"K opens it; the HUD and the tool layer hide")
	check(app.panel_open() and app.player.stillness.input_blocked(),"the tool rests and the figure stands still")
	app.fusion._input(_action("tool_fusion"))
	check(not app.fusion.is_open(),"F does not open the fusion panel behind it")
	app.riftweave._unhandled_input(_action("menu"))
	check(not app.riftweave.is_open() and app.hud.visible and app.tool_layer.visible and not app.menu_open,
		"Esc closes it, the HUD and the tool layer come back, no menu opens")
	app._unhandled_input(_action("riftweave"))
	app.show_menu()
	check(not app.riftweave.is_open() and app.tool_layer.visible,"a menu closes it first")
	app.started = false
	app.player = null
	body.free()
	app.queue_free()
	await process_frame
	print("RIFTWEAVE APP TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
