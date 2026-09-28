extends SceneTree

const SOAK_SECONDS := 60.0
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for index in range(4):
		await process_frame
	app.begin()
	app.player.controls_enabled = false
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	for index in range(4):
		await process_frame
	var portrait_updates: int = app.hud.portrait_texture_updates
	var hud_layout_updates: int = app.hud.layout_updates
	var gui_layout_updates: int = app.ui_layout_updates
	var elapsed := 0.0
	var frames := 0
	var switched_to_night := false
	while elapsed < SOAK_SECONDS:
		var before := Time.get_ticks_usec()
		await process_frame
		var frame_delta := float(Time.get_ticks_usec()-before)/1000000.0
		elapsed += frame_delta
		frames += 1
		if not switched_to_night and elapsed>=SOAK_SECONDS*0.5:
			app.session.world.state.minute = 1320
			switched_to_night = true
	check(app.player.visual_assets_ready and app.player.visual.visible,"World character remains visible for the full soak")
	check(app.hud.avatar.visible and app.hud.avatar.texture!=null,"HUD portrait remains visible for the full soak")
	check(app.hud.portrait_texture_updates==portrait_updates,"Portrait texture is not reassigned during stable play")
	check(app.hud.layout_updates==hud_layout_updates and app.ui_layout_updates==gui_layout_updates,"UI layout is not recomputed during stable play")
	print("METRIC soak %.1fs, %d frames, %.1f average FPS" % [elapsed,frames,float(frames)/elapsed])
	print("RUNTIME SOAK: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
