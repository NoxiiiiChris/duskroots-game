extends SceneTree

const Hud = preload("res://scripts/presentation/duskroot_hud.gd")
var failures := 0
var checks := 0

class InputProbe extends Node:
	var received := false
	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			received = true

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	else:
		print("PASS: "+message)

func settle() -> void:
	for i in range(3):
		await process_frame

func capture(path: String) -> void:
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../artifacts/ui-quality-v3/"+path+".png"))==OK,"Capture "+path)

func rendered_hud(app: Node) -> Image:
	await settle()
	await RenderingServer.frame_post_draw
	return app.hud.pixel_viewport.get_texture().get_image()

func grid_check(node: Node) -> bool:
	if node is Control:
		if node.position != node.position.round() or node.size != node.size.round():
			return false
		if node.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			return false
	for child in node.get_children():
		if not grid_check(child):
			return false
	return true

func run() -> void:
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(1440,900)
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await settle()
	check(app.hud is Hud,"Independent HUD")
	check(app.hud.output.size==Vector2(app.hud.NATIVE_SIZE)*app.hud.pixel_scale and app.hud.layout_updates==1,"HUD initializes its native output exactly once without resize or corner changes")
	print("UI_DISPLAY window=",root.size," stretch=",root.get_stretch_transform()," canvas=",app.UiScale.gui_canvas(root.size))
	var registry = preload("res://scripts/assets/asset_registry.gd")
	if not registry.validation_errors().is_empty():
		print("UI_TEST_REGISTRY_ERRORS ",registry.validation_errors())
	check(app.menu.size.x >= 560,"Menu has readable minimum width")
	var play_entry := app.menu_items.find_child("PlayButton",true,false) as Control
	check(app.menu_items.get_child_count()>0 and play_entry!=null and play_entry.is_visible_in_tree() and play_entry.size.y>=20,"Title contents are populated and visible")
	var fade = preload("res://scripts/presentation/duskroot_ui_fade_controller.gd").new()
	check(fade.advance(2.5)==1.0,"Idle grace lasts 2.5 seconds")
	check(is_equal_approx(fade.advance(0.1),0.9),"Idle fade reaches midpoint after 0.1 seconds")
	check(fade.advance(0.1)==0.8,"Idle opacity remains clearly visible")
	fade.set_hovered(true)
	check(fade.advance(0.2)==1.0,"Hover restores complete alpha in 0.2 seconds")
	fade.set_hovered(false)
	check(fade.advance(2.4)==1.0,"Leaving hover starts a new grace period")
	fade.reset_fade()
	check(fade.alpha==1.0 and fade.idle_elapsed==0.0,"Fade reset is deterministic")
	check(not app.hud.output_layer.visible,"Title hides output CanvasLayer")
	var typography = preload("res://scripts/presentation/duskroot_typography.gd")
	check(app.hud.name_label.get_theme_font("font")==typography.SCREEN_BOLD,"HUD name uses Rubik screen bold")
	check(app.menu.get_theme_font("font","Label")==typography.SCREEN_REGULAR,"Menu inherits Rubik screen typography")
	check(app.diagnostics.get_theme_font("font")==typography.SCREEN_REGULAR,"Developer diagnostics use Rubik screen typography")
	var ui_scale = app.UiScale
	var render_size: Vector2i = ui_scale.render_size(root)
	var canvas: Vector2i = ui_scale.gui_canvas(render_size)
	print("UI_RENDER size=",render_size," gui_scale=",ui_scale.gui_scale(render_size))
	check((app.ui_layer.scale*root.get_stretch_transform().get_scale()).is_equal_approx(Vector2.ONE*ui_scale.gui_scale(render_size)),"GUI uses effective integer screen scale")
	check(ui_scale.gui_scale(Vector2i(1920,1080))==2 and ui_scale.gui_scale(Vector2i(3840,2160))==4,"Full HD and UHD use readable GUI scaling")
	check(app.menu.position.y+app.menu.size.y<=canvas.y and app.menu.position.x+app.menu.size.x<=canvas.x,"Title menu fits logical canvas without offscreen controls")
	check(app.world_root==null,"The title generates no world")
	for glyph in "ÄÖÜäöüß·":
		check(typography.SCREEN_REGULAR.has_char(glyph.unicode_at(0)) and typography.LORE_REGULAR.has_char(glyph.unicode_at(0)),"Screen and lore fonts cover "+glyph)
	if "--visual" in OS.get_cmdline_user_args():
		await capture("typography-%dx%d-title" % [root.size.x,root.size.y])
	check(app.session.world==null and app.session.saver==null,"No world or save is open at the title")
	app.begin()
	var start_deadline := Time.get_ticks_msec()+20000
	while not app.started and Time.get_ticks_msec()<start_deadline: await physics_frame
	app.player.set_physics_process(false)
	app.session.time_frozen = true
	app.session.world.state.minute = 854
	app.player.position = Vector3(4.25,0.5,-2.75)
	app.player.facing = "west"
	await settle()
	check(app.hud.visible and app.hud.output_layer.visible and app.hud.pixel_viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"Resume activates HUD Control, output layer and viewport")
	check(app.hud.time_label.text=="DAY 01 · 14:14" and app.hud.coordinates_label.text=="X +4.2 Y +0.5 Z -2.8","Live clock and XYZ flow")
	check(app.hud.heading_label.text=="LOOK W","Live direction")
	check(app.player.visual_assets_ready and app.player.visual.visible and app.player.visual.sprite_frames.get_frame_texture("idle_south",0)!=null,"World character has a valid visible south idle frame")
	check(app.hud.avatar.visible and app.hud.avatar.texture==app.player.visual.sprite_frames.get_frame_texture("idle_south",0) and app.hud.avatar.rotation==0,"Portrait remains visible and fixed front-facing")
	check(app.hud.avatar_material.get_shader_parameter("glow_colour")==app.player.glow_tuning.colour,"Avatar colour sync")
	check(app.hud.name_label.text=="PLAYER NAME","Name remains placeholder")
	app.animation_showcase.open()
	await settle()
	check(app.animation_showcase.details.get_theme_font("font")==typography.SCREEN_REGULAR,"Animation Lab uses Rubik screen typography")
	app.animation_showcase.close()
	var portrait_updates: int = app.hud.portrait_texture_updates
	var hud_layout_updates: int = app.hud.layout_updates
	var gui_layout_updates: int = app.ui_layout_updates
	await settle()
	check(app.hud.portrait_texture_updates==portrait_updates,"Stable portrait texture is not reassigned every frame")
	check(app.hud.layout_updates==hud_layout_updates and app.ui_layout_updates==gui_layout_updates,"HUD and GUI layouts remain idle without resize or state changes")
	for label in [app.hud.name_label,app.hud.coordinates_label,app.hud.time_label,app.hud.heading_label]:
		check(label.position.x+label.size.x<=app.hud.NATIVE_SIZE.x and label.position.y+label.size.y<=app.hud.NATIVE_SIZE.y,"HUD text fits native viewport: "+label.name)
	check(grid_check(app.hud.panel),"Native Control positions/sizes and filtering stay on the pixel grid")
	check(app.hud.avatar.size==Vector2(64,64) and app.hud.avatar_ring.size.y>44.0,"Portrait is larger than the entire three-bar stack")
	check(app.hud.panel.get_node("Heart").size==Vector2(16,16),"Icons have native 16px detail")
	var first = app.hud.bars[0]
	first.set_value(-2.0)
	check(first.value==0.0,"Negative fill clamps empty")
	first.set_value(2.0)
	check(first.value==1.0,"Oversized fill clamps full")
	first.set_value(NAN)
	check(first.value==0.0,"Nonfinite fill fails empty")
	first.set_value(0.82)
	first.set_value(0.2)
	check(first.bar_material.get_shader_parameter("enable_pulse"),"Critical value enables pulse")
	first.set_value(0.82)
	check(not first.bar_material.get_shader_parameter("enable_pulse"),"Recovery stops critical pulse")
	for corner in range(4):
		app.hud.set_corner(corner)
		await settle()
		var at: Vector2 = app.hud.output.position
		var extent: Vector2 = app.hud.output.size
		check(at==at.round() and at.x>=0 and at.y>=0 and at.x+extent.x<=root.size.x and at.y+extent.y<=root.size.y,"Corner %d stays in physical viewport" % corner)
		if "--visual" in OS.get_cmdline_user_args():
			await capture("hud-minimal-%dx%d-corner%d" % [root.size.x,root.size.y,corner])
	app.hud.set_corner(Hud.Corner.BOTTOM_LEFT)
	var probe := InputProbe.new()
	root.add_child(probe)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = root.get_stretch_transform().affine_inverse()*app.hud.hover_rect.get_center()
	# The rift tool claims RMB itself (radial, A2); the check is about the
	# passive HUD not swallowing clicks, so the tool steps aside for it.
	var tool_mode: Node.ProcessMode = app.tool.process_mode if app.tool!=null else Node.PROCESS_MODE_INHERIT
	if app.tool!=null: app.tool.process_mode = Node.PROCESS_MODE_DISABLED
	root.push_input(click,true)
	if app.tool!=null: app.tool.process_mode = tool_mode
	check(probe.received,"Gameplay receives mouse clicks over passive HUD")
	probe.queue_free()
	if "--visual" in OS.get_cmdline_user_args():
		await visual_checks(app)
	app.show_menu()
	await settle()
	check(app.menu.size.x>=560,"Preserved menu retains readable width")
	check(app.menu.get_theme_font("font","Label")==typography.SCREEN_REGULAR,"Preserved menu inherits Rubik screen typography")
	check(app.menu.position.y+app.menu.size.y<=canvas.y and app.menu.position.x+app.menu.size.x<=canvas.x,"Preserved menu fits scaled canvas on both axes")
	check(app.hud.fade_controller.alpha==1.0,"Opening a modal resets HUD fade")
	if "--visual" in OS.get_cmdline_user_args():
		await capture("typography-%dx%d-pause" % [root.size.x,root.size.y])
	check(not app.hud.output_layer.visible and app.hud.pixel_viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Pause hides HUD and stops offscreen rendering")
	app.resume()
	if "--visual" in OS.get_cmdline_user_args():
		app.animation_showcase.open()
		check(app.animation_showcase.panel.size.x>=560,"Animation Lab retains readable width")
		app.animation_showcase.tabs.current_tab = 0
		await capture("typography-%dx%d-animation-lab-clips" % [root.size.x,root.size.y])
		app.animation_showcase.tabs.current_tab = 1
		await capture("typography-%dx%d-animation-lab-tuning" % [root.size.x,root.size.y])
		app.animation_showcase.close()
	app.show_menu()
	await settle()
	check(not app.hud.output_layer.visible,"Pause hides HUD")
	print("DUSKROOT HUD: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func visual_checks(app: Node) -> void:
	var first = app.hud.bars[0]
	first.set_value(0.0)
	var empty := await rendered_hud(app)
	first.set_value(1.0)
	var full := await rendered_hud(app)
	var mask: Image = first.MASK.get_image()
	var clip_ok := true
	var empty_ok := true
	var full_ok := true
	for y in range(12):
		for x in range(124):
			var a := empty.get_pixel(88+x,20+y)
			var b := full.get_pixel(88+x,20+y)
			if mask.get_pixel(x,y).a < 0.5:
				clip_ok = clip_ok and a==b
			else:
				empty_ok = empty_ok and a.r<0.10
				full_ok = full_ok and b.r>0.25
	check(clip_ok,"Rendered fill never escapes the exact atlas mask")
	check(empty_ok and full_ok,"Rendered 0 and 100 percent endpoints are exact")
	check(empty.get_pixel(67,40).a==0.0 and empty.get_pixel(110,64).a==0.0,"Gaps between floating elements are fully transparent")
	first.set_value(0.82)
	first.bar_material.set_shader_parameter("preview_time",0.0)
	var before := await rendered_hud(app)
	first.bar_material.set_shader_parameter("preview_time",0.75)
	var after := await rendered_hud(app)
	check(before.get_region(Rect2i(88,20,124,12)).get_data()!=after.get_region(Rect2i(88,20,124,12)).get_data(),"Real renderer shows stepped fluid movement over time")
	for i in range(3):
		for bar in app.hud.bars:
			bar.bar_material.set_shader_parameter("preview_time",float(i)*0.5)
		var frame := await rendered_hud(app)
		check(frame.save_png(ProjectSettings.globalize_path("res://../artifacts/ui-quality-v3/hud-fluid-phase-%d.png" % i))==OK,"Native animation evidence %d" % i)
	for bar in app.hud.bars:
		bar.bar_material.set_shader_parameter("preview_time",-1.0)
	app.session.world.state.minute = 1140
	await capture("hud-minimal-%dx%d-night" % [root.size.x,root.size.y])
	app.hud.set_process(false)
	app.hud.fade_controller.reset_fade()
	app.hud.update_hover(Vector2(-100,-100),2.7)
	check(is_equal_approx(app.hud.output.modulate.a,0.8),"Idle alpha keeps complete composited HUD visible")
	await capture("hud-%dx%d-idle" % [root.size.x,root.size.y])
	app.hud.update_hover(app.hud.hover_rect.get_center(),0.2)
	check(app.hud.output.modulate.a==1.0,"Hover rectangle restores complete HUD")
	await capture("hud-%dx%d-hover" % [root.size.x,root.size.y])
	app.hud.set_process(true)
