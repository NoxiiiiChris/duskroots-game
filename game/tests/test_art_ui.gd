extends SceneTree

const Catalog = preload("res://scripts/assets/asset_loader.gd")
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

func first_texture_rect(node: Node) -> TextureRect:
	for child in node.get_children():
		if child is TextureRect:
			return child
		var nested := first_texture_rect(child)
		if nested!=null:
			return nested
	return null

func run() -> void:
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await frames(5)

	check(app.get_window().title=="Duskroots","Window uses the current Duskroots product name")
	check(ProjectSettings.get_setting("application/config/name")=="Duskroot","Stable project identifier preserves existing save directory")
	check(app.name=="Duskroot","Main scene root uses the Duskroot name")
	check(app.menu.position.y+app.menu.size.y<=root.get_visible_rect().size.y+1.0,"Duskroot title menu fits the logical viewport")
	check(not app.menu_scrim.visible and app.backdrop.visible and app.world_root==null,"The title floats over the space backdrop (no scrim) and generates no world")
	app.begin()
	var start_deadline := Time.get_ticks_msec()+20000
	while not app.started and Time.get_ticks_msec()<start_deadline: await physics_frame
	# The running session drives the atmosphere from its clock: pin it to noon
	# so the daylight/night checks below control the light themselves.
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	# The Duskroot full-frame filter is removed until post-processing is rebuilt (user decision 2026-09-26).
	check(app.get_node_or_null("GlobalPostProcess")==null,"No full-frame filter over the world")
	var player_light: Node = app.player.get_node_or_null("PlayerLight")
	check(player_light!=null and player_light.get_node_or_null("WarmCharacterLight") is OmniLight3D and is_zero_approx((player_light.get_node("WarmCharacterLight") as OmniLight3D).light_energy),"Player has no radial world-light halo")
	var player_glow := app.player.glow_overlay.material_override as ShaderMaterial
	check(player_light!=null and player_light.get_node_or_null("CharacterGlow")==null and _sprite_is_plain(app.player) and player_glow!=null and player_glow.shader.resource_path.ends_with("dr_character_white_glow.gdshader") and player_glow.get_shader_parameter("sprite_texture") is Texture2D,"Player's unmodified sprite is rendered 1:1 beneath the synchronized glow overlay")
	var player_glow_source := FileAccess.get_file_as_string("res://art/shaders/character/dr_character_white_glow.gdshader")
	check(player_glow_source.contains("white_mask") and player_glow_source.contains("white_threshold") and player_glow_source.contains("nearby_white") and player_glow_source.contains("outer_outline") and player_glow_source.contains("night_factor"),"Player shader derives a soft white-detail glow and thicker night-only outline")
	check(app.flashlight is Node3D,"Duskroot flashlight is attached to the presentation scene")
	check(app.flashlight.cone is MeshInstance3D and app.flashlight.cone.material_override is ShaderMaterial and (app.flashlight.cone.mesh as QuadMesh).size.x<2.0,"Flashlight renders one compact cone mesh")
	check(app.flashlight.cone_material.shader.resource_path.ends_with("dr_lighting_flashlight_cone.gdshader"),"Flashlight uses the Duskroot cone shader without a radial spot")
	check(FileAccess.file_exists("res://art/references/game_style/main_logo.png"),"Duskroot title logo reference is available")
	# World-sprite lighting rule (user request 2026-09-26): every lit sprite shader is lit
	# like the ground, and no script lights a world sprite with the camera-facing normal.
	var sprite_shaders_ok := true
	for file in DirAccess.get_files_at("res://art/shaders/character"):
		if not file.ends_with(".gdshader"): continue
		var code := FileAccess.get_file_as_string("res://art/shaders/character/"+file)
		if code.contains("frame_texture") and code.contains("shader_type spatial") and not code.contains("unshaded"):
			sprite_shaders_ok = sprite_shaders_ok and code.contains("dr_lighting_sprite_world.gdshaderinc") and code.contains("DR_SPRITE_WORLD_NORMAL")
	check(sprite_shaders_ok,"Lit world-sprite shaders use the ground-normal lighting include")
	var shaded_scripts: Array[String] = []
	var folders := ["res://scripts"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder): folders.append(folder+"/"+sub)
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd") and FileAccess.get_file_as_string(folder+"/"+file).replace(" ","").contains(".shaded=true"):
				shaded_scripts.append(file)
	check(shaded_scripts.is_empty(),"No world sprite uses SpriteBase3D.shaded (use WorldSpriteLight): "+", ".join(shaded_scripts))
	var world_shader_source := FileAccess.get_file_as_string("res://art/shaders/world/dr_world_duskroot_surface.gdshader")
	check(world_shader_source.contains("filter_nearest") and world_shader_source.contains("dr_triplanar") and world_shader_source.contains("colour_bands") and world_shader_source.contains("indigo_tint") and world_shader_source.contains("amber_tint"),"World shader keeps nearest triplanar sampling, colour bands and Duskroot night response")
	for surface_name: String in ["wood","plank","plaster","stone","shingle","thatch","metal","cloth","foliage","ground"]:
		var surface_path := "res://art/3d/materials/surfaces/dr_world_%s.tres" % surface_name
		var surface_material := load(surface_path) as ShaderMaterial
		check(surface_material!=null and surface_material.shader!=null and surface_material.shader.resource_path.ends_with("dr_world_duskroot_surface.gdshader") and surface_material.get_shader_parameter("albedo_texture") is Texture2D and surface_material.get_shader_parameter("normal_texture") is Texture2D and surface_material.get_shader_parameter("orm_texture") is Texture2D,"Compatibility renderer loads complete Duskroot surface material: "+surface_name)
	var title_logo := first_texture_rect(app.menu)
	check(title_logo!=null and title_logo.texture.resource_path.ends_with("main_logo.png"),"Title menu renders the supplied Duskroot logo")

	check(app.player.visual is AnimatedSprite3D,"Player uses a real 2D AnimatedSprite3D billboard")
	check(app.player.occluded_outline is AnimatedSprite3D,"Occlusion pass shares the animated 2D representation")
	check(Catalog.available_ids("characters").size()==5,"All supplied character sheets and the active Duskroot sequence are available")
	check(Catalog.available_ids("animals").size()==3,"All three supplied animal sheets are available")
	check(Catalog.available_ids("npcs").size()==1,"The supplied merchant sheet is available")
	check(Catalog.available_ids("creatures").size()==3,"All three supplied creature sheets are available")
	check(not FileAccess.file_exists("res://art/farmer_sheet.svg") and not FileAccess.file_exists("res://art/farmer.svg"),"Legacy farmer assets are retired from the active art folder")
	check(not FileAccess.file_exists("res://art/item_icons.svg"),"Legacy item atlas is retired from the active art folder")
	check(not app.has_node("TemporarySpriteFixtures"),"No supplied fixture is instantiated in the main world")
	# Reusable asset review stays covered without repopulating the gameplay world.
	var review_actor = load("res://scripts/presentation/sprite_actor.gd").new()
	check(review_actor.configure("animals",Catalog.available_ids("animals")[0]),"Retained Asset Lab actor loads an animal in isolation")
	var review_viewport := SubViewport.new()
	review_viewport.own_world_3d = true
	root.add_child(review_viewport)
	review_viewport.add_child(review_actor)
	check(review_actor.get_node("ActorLight/WarmCharacterLight") is OmniLight3D,"Isolated review actor retains local light support")
	review_viewport.free()
	var character: Dictionary = Catalog.entry("characters","rifthollow")
	for direction: String in character.directions:
		var idle_name := "idle_"+direction
		var idle_meta: Dictionary = character.animations.get(idle_name,{})
		var expected_idle_count := int(idle_meta.get("frameCount",1))
		check(app.player.visual.sprite_frames.has_animation(idle_name) and app.player.visual.sprite_frames.get_frame_count(idle_name)==expected_idle_count,"Duskroot exposes the manifest idle for "+direction)
		check(app.player.visual.sprite_frames.has_animation("walk_"+direction) and app.player.visual.sprite_frames.get_frame_count("walk_"+direction)==8,"Duskroot exposes the reviewed eight-frame walk sequence for "+direction)
		var run_name := "run_"+direction
		var walk_name := "walk_"+direction
		if character.animations.has(run_name):
			var run_meta: Dictionary = character.animations[run_name]
			var run_paths: Array = Catalog.sequence_frame_paths(character).get(run_name,[])
			var walk_paths: Array = Catalog.sequence_frame_paths(character).get(walk_name,[])
			var run_texture := app.player.visual.sprite_frames.get_frame_texture(run_name,0) as Texture2D if app.player.visual.sprite_frames.has_animation(run_name) else null
			var walk_texture := app.player.visual.sprite_frames.get_frame_texture(walk_name,0) as Texture2D if app.player.visual.sprite_frames.has_animation(walk_name) else null
			check(app.player.visual.sprite_frames.has_animation(run_name) and app.player.visual.sprite_frames.get_frame_count(run_name)==int(run_meta.get("frameCount",0)) and run_paths.size()==int(run_meta.get("frameCount",0)) and run_paths!=walk_paths and run_texture!=null and walk_texture!=null and run_texture.resource_path!=walk_texture.resource_path,"Duskroot uses the distinct manifest Run clip for "+direction)
		else:
			var run_texture := app.player.visual.sprite_frames.get_frame_texture(run_name,0) as Texture2D if app.player.visual.sprite_frames.has_animation(run_name) else null
			var walk_texture := app.player.visual.sprite_frames.get_frame_texture(walk_name,0) as Texture2D if app.player.visual.sprite_frames.has_animation(walk_name) else null
			check(run_texture!=null and walk_texture!=null and app.player.visual.sprite_frames.get_frame_count(run_name)==9 and run_texture.resource_path==walk_texture.resource_path,"Duskroot uses the compatibility Walk alias for running only when no manifest Run exists in "+direction)
	check(is_equal_approx(app.player.walk_speed(),1.9) and is_equal_approx(app.player.run_speed(),3.9) and is_equal_approx(app.player.walk_animation_rate(),1.0),"Duskroot uses the stride-synced movement speeds (2026-09-23)")
	check(is_equal_approx(app.player.visual.pixel_size,Catalog.render_pixel_size("characters","rifthollow",4.2)),"Duskroot player sprite uses the enlarged authored presentation scale")

	var farm_nodes: Array[Node] = app.world_root.find_children("*Soil*","",true,false)+app.world_root.find_children("*Crop*","",true,false)
	check(app.world_root.has_node("BootstrapSurface") and farm_nodes.is_empty(),"Clean bootstrap has its neutral surface and no soil/crop presenter")
	await frames(2)
	check(not app.menu_scrim.visible,"Starting Duskroot removes the menu scrim")
	check(app.player.visual.animation=="idle_south","Player settles into the south idle animation")
	app.apply_atmosphere(0.0)
	check(is_equal_approx(float(player_glow.get_shader_parameter("night_factor")),0.0),"Player glow is disabled in daylight")
	app.apply_atmosphere(1.0)
	check(float(player_glow.get_shader_parameter("night_factor"))>0.99,"Player glow activates with the night atmosphere")
	app.apply_atmosphere(0.0)
	check(is_equal_approx(float(player_glow.get_shader_parameter("night_factor")),0.0),"Player glow turns off again in daylight")
	var rift_light := app.player.get_node_or_null("RiftNightLight") as OmniLight3D
	await frames(2)
	check(rift_light!=null and not rift_light.visible and is_zero_approx(rift_light.light_energy),"Rift light emits nothing in daylight")
	app.session.world.state.minute = 1380
	# The atmosphere follows the clock in _process; physics frames can catch up
	# several ticks under load without a process frame in between.
	for i in range(2): await process_frame
	check(rift_light!=null and rift_light.visible and rift_light.light_energy>0.3,"Rift light emits into the world at night")
	var resting_pulse: float = app.player.glow_pulse_value(0.0)
	var pulse_low: float = resting_pulse
	var pulse_high: float = resting_pulse
	for step in range(240):
		var sampled: float = app.player.glow_pulse_value(float(step)*0.05)
		pulse_low = minf(pulse_low,sampled)
		pulse_high = maxf(pulse_high,sampled)
	check(pulse_low>0.80 and pulse_high<1.20 and pulse_high-pulse_low>0.20,"Night glow breathes within a restrained band")
	app.session.world.state.minute = 720
	await frames(2)
	app.player.play_tool_action()
	check(app.player.action_locked and app.player.visual.animation=="action_south","Tool action enters its directional fallback clip")
	await create_timer(0.85).timeout
	check(not app.player.action_locked,"Tool action unlocks after the non-looping clip")

	app.show_menu()
	await frames(2)
	check(app.menu.visible and app.menu_scrim.visible,"Preserved menu opens with its modal scrim")
	check(not app.player.controls_enabled,"Preserved pause modal captures gameplay controls after excision")
	check(not app.session.has_method("open_bag"),"Session exposes no removed modal entry point")
	check(not InputMap.has_action("inventory"),"No retired modal action is installed")
	app.resume()

	print("ART UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A4 sprite depth rule: the player sprite may only carry the depth-rule
## shader, which draws the frame 1:1 (no recolouring) and corrects depth.
func _sprite_is_plain(player: Node) -> bool:
	var material := player.visual.material_override as ShaderMaterial
	return material!=null and material.shader.resource_path.ends_with("dr_character_sprite.gdshader") and material.get_shader_parameter("sprite_texture") is Texture2D
