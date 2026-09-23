class_name DuskrootsAssetLab
extends Node3D

const Registry := preload("res://scripts/assets/asset_registry.gd")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")
const Loader := preload("res://scripts/assets/asset_loader.gd")
const Contract := preload("res://scripts/assets/asset_contract.gd")
const Actor := preload("res://scripts/assets/generated_asset_actor.gd")
const PreviewStage := preload("res://scripts/world/world_root.gd")
const PostProcess := preload("res://scripts/presentation/post_process.gd")
const Typography := preload("res://scripts/presentation/duskroot_typography.gd")
const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
const STATES := ["idle","walk","run","action"]

var actor: Node3D
var reference_actor: Node3D
var asset_picker: OptionButton
var state_picker: OptionButton
var direction_picker: OptionButton
var details: Label
var review_status: Label
var review_head_gate: CheckButton
var review_body_gate: CheckButton
var night_toggle: CheckButton
var promote_button: Button
var reject_button: Button
var generation_asset_id: LineEdit
var generation_instructions: TextEdit
var generation_mode: OptionButton
var generation_body_preset: OptionButton
var generation_reference_strategy: OptionButton
var generation_size: SpinBox
var generation_seed: LineEdit
var generation_token: LineEdit
var generation_acknowledgement: CheckButton
var generate_live_button: Button
var generation_status: Label
var generation_confirmation: ConfirmationDialog
var generation_pid := -1
var ui_tabs: TabContainer
var review_origin := Vector3(-1.35,0.1,-3)
var motion_clock := 0.0
var pixel_ui_layer: CanvasLayer
var ui_scroll: ScrollContainer
var preview_camera: Camera3D

func layout_pixel_ui() -> void:
	var render_size := UiScale.render_size(get_viewport())
	var factor := UiScale.gui_scale(render_size)
	var canvas := UiScale.gui_canvas(render_size)
	UiScale.apply_layer(pixel_ui_layer,get_viewport(),factor)
	if ui_scroll != null:
		ui_scroll.custom_minimum_size = Vector2(UiScale.panel_width(canvas)-36,minf(730,canvas.y-92))
		ui_scroll.get_parent().reset_size()
	if preview_camera != null:
		# Center actors in the remaining canvas beside the enlarged review tools.
		preview_camera.h_offset = -preview_camera.size*(UiScale.PANEL_WIDTH+28)*factor*0.5/maxf(1,render_size.y)

func _ready() -> void:
	get_window().title = "Duskroots · Asset Lab"
	build_world()
	build_ui()
	UiScale.readable_controls(pixel_ui_layer)
	layout_pixel_ui()
	if "--generator-tab" in OS.get_cmdline_user_args():
		ui_tabs.current_tab = 1
	select_requested_candidate()
	refresh_asset()
	if "--capture-asset-lab" in OS.get_cmdline_user_args():
		capture_after_frames()
	elif "--smoke-asset-lab" in OS.get_cmdline_user_args():
		smoke_after_frames()

func build_world() -> void:
	var stage := PreviewStage.new()
	add_child(stage)
	stage.name = "NeutralPreviewStage"
	actor = Actor.new()
	actor.name = "AssetUnderReview"
	actor.position = review_origin
	add_child(actor)
	reference_actor = Actor.new()
	reference_actor.name = "AcceptedReference"
	reference_actor.position = Vector3(1.35,0.1,-3)
	add_child(reference_actor)
	reference_actor.configure("characters","duskroot_default")
	add_marker(actor.position,Color("e1c682"),"REVIEW")
	add_marker(reference_actor.position,Color("8cb6c7"),"REFERENCE")
	var camera := Camera3D.new()
	preview_camera = camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	var focus := Vector3(0,1.5,-3)
	camera.position = Vector3(9,9,9)+focus
	add_child(camera)
	camera.look_at(focus,Vector3.UP)
	camera.make_current()
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("0a1026")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("182044")
	environment.ambient_light_energy = 0.10
	world.environment = environment
	world.set_meta("asset_lab_environment",environment)
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-28,0)
	sun.light_color = Color("66708a")
	sun.light_energy = 0.20
	sun.shadow_enabled = true
	add_child(sun)
	add_child(PostProcess.new())

func add_marker(at: Vector3, color: Color, text: String) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color*0.35
	for size: Vector3 in [Vector3(1.4,0.025,0.045),Vector3(0.045,0.025,1.4)]:
		var marker := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		marker.mesh = mesh
		marker.material_override = material
		marker.position = Vector3(at.x,0.045,at.z)
		add_child(marker)
	var caption := Label3D.new()
	caption.font = preload("res://scripts/presentation/duskroot_typography.gd").LORE_REGULAR
	caption.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	caption.text = text
	caption.position = at+Vector3(0,3.2,0)
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.font_size = 34
	caption.pixel_size = 0.008
	caption.modulate = color
	caption.outline_size = 8
	add_child(caption)

func build_ui() -> void:
	var layer := CanvasLayer.new()
	pixel_ui_layer = layer
	layer.layer = 110
	add_child(layer)
	layout_pixel_ui()
	get_viewport().size_changed.connect(layout_pixel_ui)
	var panel := PanelContainer.new()
	panel.position = Vector2(28,28)
	panel.custom_minimum_size = Vector2(UiScale.PANEL_WIDTH,0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08,0.06,0.12,0.96)
	style.border_color = Color("b88a5c")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel",style)
	layer.add_child(panel)
	ui_scroll = ScrollContainer.new()
	ui_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(ui_scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",9)
	ui_scroll.add_child(column)
	column.add_child(make_label("DUSKROOTS ASSET LAB",20,Color("e1c682")))
	column.add_child(make_label("Registry-backed runtime preview · development only",13,Color("c9ceb5")))
	ui_tabs = TabContainer.new()
	ui_tabs.custom_minimum_size = Vector2(354,390)
	column.add_child(ui_tabs)
	var review := VBoxContainer.new()
	review.name = "Review"
	review.add_theme_constant_override("separation",9)
	ui_tabs.add_child(review)
	asset_picker = OptionButton.new()
	populate_asset_picker()
	asset_picker.item_selected.connect(func(_index: int) -> void: refresh_asset())
	review.add_child(asset_picker)
	var row := HBoxContainer.new()
	state_picker = OptionButton.new()
	for state: String in STATES:
		state_picker.add_item(state)
	state_picker.item_selected.connect(func(_index: int) -> void: refresh_clip())
	row.add_child(state_picker)
	direction_picker = OptionButton.new()
	for direction: String in DIRECTIONS:
		direction_picker.add_item(direction)
	direction_picker.select(4)
	direction_picker.item_selected.connect(func(_index: int) -> void: refresh_clip())
	row.add_child(direction_picker)
	review.add_child(row)
	details = make_label("",14,Color("f3e9cc"))
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	review.add_child(details)
	night_toggle = CheckButton.new()
	night_toggle.text = "Night preview"
	night_toggle.button_pressed = true
	night_toggle.toggled.connect(set_night)
	review.add_child(night_toggle)
	review.add_child(make_label("VISUAL GATES · rear head = one smooth dome · body preset = front / side / 3/4 / rear",11,Color("8cb6c7")))
	review_status = make_label("Keep staging until technical and visual review pass.",13,Color("e6a57a"))
	review_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	review.add_child(review_status)
	review_head_gate = CheckButton.new()
	review_head_gate.text = "Rear head checked · one smooth dome in N / NE / NW"
	review_head_gate.toggled.connect(func(_enabled: bool) -> void: update_promotion_gate())
	review.add_child(review_head_gate)
	review_body_gate = CheckButton.new()
	review_body_gate.text = "Body checked · selected preset reads in all 8 views"
	review_body_gate.toggled.connect(func(_enabled: bool) -> void: update_promotion_gate())
	review.add_child(review_body_gate)
	var buttons := HBoxContainer.new()
	var keep := Button.new()
	keep.text = "Keep staging"
	keep.pressed.connect(func() -> void: review_status.text = "Candidate retained in staging; no files changed.")
	buttons.add_child(keep)
	promote_button = Button.new()
	promote_button.text = "Promote"
	promote_button.pressed.connect(promote_selected)
	buttons.add_child(promote_button)
	reject_button = Button.new()
	reject_button.text = "Reject"
	reject_button.pressed.connect(reject_selected)
	buttons.add_child(reject_button)
	review.add_child(buttons)
	var generate := VBoxContainer.new()
	generate.name = "Generate"
	generate.add_theme_constant_override("separation",7)
	ui_tabs.add_child(generate)
	build_generator_ui(generate,layer)

func build_generator_ui(parent: VBoxContainer, layer: CanvasLayer) -> void:
	parent.add_child(make_label("Runtime style: duskroots_rifthollow_v1 · staging candidate: v2",12,Color("8cb6c7")))
	parent.add_child(make_label("Default identity reference · N · NE · E · SE · S · SW · W · NW",11,Color("c9ceb5")))
	generation_asset_id = LineEdit.new()
	generation_asset_id.placeholder_text = "asset-id"
	generation_asset_id.text = "rifthollow-player-female-v2"
	parent.add_child(generation_asset_id)
	generation_instructions = TextEdit.new()
	generation_instructions.placeholder_text = "Describe identity, clothing, role and Rift accent only. Body shape and the binding game style are controlled below."
	generation_instructions.custom_minimum_size = Vector2(0,82)
	generation_instructions.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	parent.add_child(generation_instructions)
	generation_body_preset = OptionButton.new()
	generation_body_preset.add_item("Feminine · slender")
	generation_body_preset.set_item_metadata(0,"feminine-slender")
	generation_body_preset.add_item("Neutral · compact")
	generation_body_preset.set_item_metadata(1,"neutral")
	generation_body_preset.add_item("Masculine · broad")
	generation_body_preset.set_item_metadata(2,"masculine-broad")
	generation_body_preset.tooltip_text = "Staging v2 silhouette contract applied consistently to all generated directions."
	parent.add_child(generation_body_preset)
	generation_reference_strategy = OptionButton.new()
	generation_reference_strategy.add_item("Default Rifthollow · all 8 views")
	generation_reference_strategy.set_item_metadata(0,"default-8-view")
	generation_reference_strategy.add_item("From scratch · no identity reference")
	generation_reference_strategy.set_item_metadata(1,"from-scratch")
	generation_reference_strategy.item_selected.connect(generation_settings_changed)
	generation_reference_strategy.tooltip_text = "The default binds every directional sprite and its PixelLab source character."
	parent.add_child(generation_reference_strategy)
	var settings := HBoxContainer.new()
	generation_mode = OptionButton.new()
	generation_mode.add_item("standard")
	generation_mode.add_item("pro")
	generation_mode.item_selected.connect(generation_settings_changed)
	settings.add_child(generation_mode)
	generation_size = SpinBox.new()
	generation_size.min_value = 32
	generation_size.max_value = 256
	generation_size.step = 1
	generation_size.value = 256
	generation_size.tooltip_text = "Frame size; Pro is limited to 168 pixels."
	settings.add_child(generation_size)
	generation_seed = LineEdit.new()
	generation_seed.placeholder_text = "seed"
	generation_seed.custom_minimum_size.x = 110
	settings.add_child(generation_seed)
	parent.add_child(settings)
	generation_token = LineEdit.new()
	generation_token.placeholder_text = "PixelLab API key (memory only)"
	generation_token.secret = true
	generation_token.text_changed.connect(func(_value: String) -> void: update_live_button())
	parent.add_child(generation_token)
	parent.add_child(make_label("The key is never saved, logged or passed as a command argument.",11,Color("c9ceb5")))
	generation_acknowledgement = CheckButton.new()
	generation_acknowledgement.text = "I understand Live uses PixelLab balance"
	generation_acknowledgement.toggled.connect(func(_enabled: bool) -> void: update_live_button())
	parent.add_child(generation_acknowledgement)
	var actions := HBoxContainer.new()
	var dry_run := Button.new()
	dry_run.text = "Save dry run"
	dry_run.pressed.connect(run_generation_dry)
	actions.add_child(dry_run)
	generate_live_button = Button.new()
	generate_live_button.text = "Generate live"
	generate_live_button.disabled = true
	generate_live_button.pressed.connect(request_live_generation)
	actions.add_child(generate_live_button)
	parent.add_child(actions)
	generation_status = make_label("Dry run is the default. No request has been sent.",12,Color("e6a57a"))
	generation_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(generation_status)
	generation_confirmation = ConfirmationDialog.new()
	generation_confirmation.title = "Start PixelLab generation?"
	generation_confirmation.dialog_text = "This starts character and animation jobs that can consume PixelLab balance. With the default reference, the full eight-view Rifthollow is binding. The API key is held only long enough to spawn the local child process."
	generation_confirmation.ok_button_text = "Generate live"
	generation_confirmation.confirmed.connect(start_live_generation)
	layer.add_child(generation_confirmation)
	generation_settings_changed(0)

func populate_asset_picker(preferred: String = "") -> void:
	if asset_picker==null:
		return
	var target := preferred
	if target.is_empty() and asset_picker.item_count>0:
		target = selected_id()
	if target.is_empty():
		target = Registry.active_asset("player","duskroot_default")
	asset_picker.clear()
	for asset_id: String in Registry.available_ids("characters",true):
		asset_picker.add_item(asset_id)
		if asset_id==target:
			asset_picker.select(asset_picker.item_count-1)

func make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	return label

func selected_id() -> String:
	return asset_picker.get_item_text(asset_picker.selected) if asset_picker.item_count>0 else ""

func select_requested_candidate() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--candidate="):
			continue
		var requested := argument.trim_prefix("--candidate=")
		for index in range(asset_picker.item_count):
			if asset_picker.get_item_text(index)==requested:
				asset_picker.select(index)

func refresh_asset() -> void:
	if selected_id().is_empty() or not actor.configure("characters",selected_id()):
		details.text = "No runtime-compatible character selected."
		return
	refresh_clip()
	var entry := Registry.entry("characters",selected_id())
	var staging := str(entry.get("status",""))=="staging"
	var validation := validation_report() if staging else {}
	var validation_passed := bool(validation.get("passed",false))
	review_head_gate.button_pressed = false
	review_body_gate.button_pressed = false
	review_head_gate.disabled = not staging or not validation_passed
	review_body_gate.disabled = not staging or not validation_passed
	update_promotion_gate()
	reject_button.disabled = not staging
	if staging:
		var error_count := (validation.get("errors",[]) as Array).size()
		review_status.text = "Technical validation: PASS · now verify smooth rear head and the selected body preset in every direction." if validation_passed else "Technical validation: %s · %d issue(s)." % ["FAIL" if not validation.is_empty() else "NOT RUN",error_count]
	else:
		review_status.text = "Registered %s asset · candidate actions disabled." % str(entry.get("status","unknown"))

func update_promotion_gate() -> void:
	if promote_button==null or review_head_gate==null or review_body_gate==null:
		return
	var entry := Registry.entry("characters",selected_id())
	var staging := str(entry.get("status",""))=="staging"
	var validation_passed := bool(validation_report().get("passed",false)) if staging else false
	promote_button.disabled = not staging or not validation_passed or not review_head_gate.button_pressed or not review_body_gate.button_pressed

func validation_report() -> Dictionary:
	var path := "res://assets/staging/%s/validation.json" % selected_id()
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func refresh_clip() -> void:
	if actor==null or actor.visual==null:
		return
	var clip: String = str(STATES[state_picker.selected])+"_"+str(DIRECTIONS[direction_picker.selected])
	if not actor.play_state(clip):
		details.text = "%s\nUnavailable in registry." % clip
		return
	if reference_actor!=null:
		reference_actor.play_state(clip)
	var frames: SpriteFrames = actor.visual.sprite_frames
	var entry := Registry.entry("characters",selected_id())
	var frame: Dictionary = entry.get("frame",{})
	details.text = "%s · %s\n%d frames · %.2f FPS · %s\n%d×%d · anchor %s · style %s" % [
		selected_id(),clip,frames.get_frame_count(clip),frames.get_animation_speed(clip),
		"loop" if frames.get_animation_loop(clip) else "one-shot",
		int(frame.get("width",0)),int(frame.get("height",0)),str(frame.get("anchor",[])),str(entry.get("style_profile",""))]

func set_night(enabled: bool) -> void:
	var world := get_node_or_null("WorldEnvironment")
	if world==null:
		for child in get_children():
			if child is WorldEnvironment:
				world = child
				break
	if world==null:
		return
	var environment: Environment = world.environment
	environment.background_color = Color("0a1026") if enabled else Color("687b78")
	environment.ambient_light_color = Color("182044") if enabled else Color("87959b")
	environment.ambient_light_energy = 0.10 if enabled else 0.30

func _process(delta: float) -> void:
	if actor==null or state_picker==null:
		return
	if generation_pid>0 and not OS.is_process_running(generation_pid):
		generation_pid = -1
		generation_status.text = "Generation process ended. Review staging and validation before promotion."
		populate_asset_picker()
		update_live_button()
	motion_clock += delta
	var state := str(STATES[state_picker.selected])
	if state in ["walk","run"]:
		var rate := 1.8 if state=="run" else 1.0
		actor.position.x = review_origin.x+sin(motion_clock*rate)*0.75
	else:
		actor.position = review_origin

func generation_settings_changed(_index: int) -> void:
	var mode := generation_mode.get_item_text(generation_mode.selected)
	var reference_strategy := str(generation_reference_strategy.get_item_metadata(generation_reference_strategy.selected))
	generation_size.max_value = 168 if mode=="pro" else 256
	if mode=="pro" and generation_size.value>168:
		generation_size.value = 168
	elif mode=="standard" and reference_strategy=="default-8-view":
		generation_size.value = 256
	generation_size.editable = not (mode=="standard" and reference_strategy=="default-8-view")
	update_live_button()

func update_live_button() -> void:
	if generate_live_button==null:
		return
	generate_live_button.disabled = generation_pid>0 or generation_token.text.is_empty() or not generation_acknowledgement.button_pressed

func generation_input_error(live: bool) -> String:
	var asset_id := generation_asset_id.text.strip_edges()
	if not Contract.safe_id(asset_id):
		return "Asset ID must be 2–64 lowercase letters, digits, underscores or hyphens."
	if generation_instructions.text.strip_edges().is_empty():
		return "Enter generation instructions for the character."
	if generation_instructions.text.length()>280:
		return "Generation instructions must not exceed 280 characters for controlled multi-view edits."
	if not generation_seed.text.strip_edges().is_empty() and not generation_seed.text.strip_edges().is_valid_int():
		return "Seed must be an integer."
	if generation_mode.get_item_text(generation_mode.selected)=="pro" and generation_size.value>168:
		return "PixelLab Pro character size cannot exceed 168."
	var reference_strategy := str(generation_reference_strategy.get_item_metadata(generation_reference_strategy.selected))
	if generation_mode.get_item_text(generation_mode.selected)=="standard" and reference_strategy=="default-8-view" and generation_size.value!=256:
		return "Standard eight-view variants retain the 256px source canvas."
	if live and generation_token.text.is_empty():
		return "Enter a PixelLab API key for this live run."
	return ""

func generation_arguments(live: bool) -> PackedStringArray:
	var mode := generation_mode.get_item_text(generation_mode.selected)
	var arguments := PackedStringArray([
		cli_path(),"generate","character",
		"--id",generation_asset_id.text.strip_edges(),
		"--description",generation_instructions.text.strip_edges(),
		"--style","duskroots_rifthollow_v2",
		"--body-preset",str(generation_body_preset.get_item_metadata(generation_body_preset.selected)),
		"--reference-strategy",str(generation_reference_strategy.get_item_metadata(generation_reference_strategy.selected)),
		"--mode",mode,
		"--animation-mode","pro" if mode=="pro" else "v3",
		"--size",str(int(generation_size.value)),
	])
	var seed := generation_seed.text.strip_edges()
	if not seed.is_empty():
		arguments.append_array(PackedStringArray(["--seed",seed]))
	if live:
		arguments.append("--live")
	return arguments

func run_generation_dry() -> void:
	var problem := generation_input_error(false)
	if not problem.is_empty():
		generation_status.text = problem
		return
	var exit_code := OS.execute("python3",generation_arguments(false))
	generation_status.text = "Dry-run request saved to staging; no PixelLab call was made." if exit_code==0 else "Dry run failed. Check the terminal for the validation error."

func request_live_generation() -> void:
	var problem := generation_input_error(true)
	if not problem.is_empty():
		generation_status.text = problem
		return
	generation_confirmation.popup_centered()

func start_live_generation() -> void:
	var problem := generation_input_error(true)
	if not problem.is_empty():
		generation_status.text = problem
		return
	var previous_token := OS.get_environment("PIXELLAB_API_TOKEN")
	var had_previous_token := OS.has_environment("PIXELLAB_API_TOKEN")
	OS.set_environment("PIXELLAB_API_TOKEN",generation_token.text)
	generation_pid = OS.create_process("python3",generation_arguments(true))
	if had_previous_token:
		OS.set_environment("PIXELLAB_API_TOKEN",previous_token)
	else:
		OS.unset_environment("PIXELLAB_API_TOKEN")
	generation_token.clear()
	generation_acknowledgement.button_pressed = false
	if generation_pid>0:
		generation_status.text = "Live generation started in process %d. The key field and parent environment were cleared." % generation_pid
	else:
		generation_status.text = "Could not start the local PixelLab process. No key was retained."
	update_live_button()

func cli_path() -> String:
	return ProjectSettings.globalize_path("res://../tools/pixellab/cli.py").simplify_path()

func promote_selected() -> void:
	var exit_code := OS.execute("python3",[
		cli_path(),"candidate","promote",selected_id(),
		"--approved-by","asset-lab",
		"--rear-head-reviewed",
		"--body-preset-reviewed",
	])
	review_status.text = "Promoted successfully; restart Asset Lab to reload." if exit_code==0 else "Promotion failed; run candidate validate in the terminal."

func reject_selected() -> void:
	var exit_code := OS.execute("python3",[cli_path(),"candidate","reject",selected_id(),"--reason","Rejected in Asset Lab visual review","--reviewed-by","asset-lab"])
	review_status.text = "Rejected and retained for provenance." if exit_code==0 else "Rejection command failed."

func capture_after_frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name()=="headless":
		push_error("Asset Lab capture requires a graphical display.")
		get_tree().quit(2)
		return
	var image := get_viewport().get_texture().get_image()
	if image==null:
		push_error("Asset Lab viewport did not return an image.")
		get_tree().quit(2)
		return
	var capture_name := "asset-lab"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-name="):
			var requested := argument.trim_prefix("--capture-name=")
			if requested.is_valid_filename() and not requested.is_empty():
				capture_name = requested
			else:
				push_error("Capture name must be a filename without directories; no image written.")
				get_tree().quit(2)
				return
	var path := ProjectSettings.globalize_path("res://../artifacts/%s.png" % capture_name).simplify_path()
	var error := image.save_png(path)
	print("ASSET_LAB_CAPTURE: "+path+" error="+str(error))
	get_tree().quit(0 if error==OK else 1)

func smoke_after_frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var configured := actor!=null and actor.visual!=null and asset_picker.item_count>0
	var typography_ready := details!=null and details.get_theme_font("font")==Typography.SCREEN_REGULAR
	configured = configured and typography_ready
	print("ASSET_LAB_SMOKE: "+("PASS" if configured else "FAIL"))
	get_tree().quit(0 if configured else 1)
