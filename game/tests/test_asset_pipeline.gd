extends SceneTree

const Contract := preload("res://scripts/assets/asset_contract.gd")
const Registry := preload("res://scripts/assets/asset_registry.gd")
const Loader := preload("res://scripts/assets/asset_loader.gd")
const Actor := preload("res://scripts/assets/generated_asset_actor.gd")
const Player := preload("res://scripts/gameplay/player.gd")
const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
const STATES := ["idle","walk","run","action"]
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
	Registry.reload()
	check(Registry.validation_errors().is_empty(),"Asset registry satisfies schema and path contracts")
	check(Registry.data().get("assets",{}).size()==95,"All 95 legacy asset records are retained in the new registry")
	check(Registry.active_asset("player")=="duskroot_default","Stable player id remains selected through the new registry")
	var profile := Registry.style_profile()
	check(profile.get("id","")=="duskroots_rifthollow_v1" and profile.get("character",{}).get("directions",[])==DIRECTIONS,"Binding production Rifthollow v1 style profile declares all eight directions")
	var preview_profile := Registry.style_profile("duskroots_rifthollow_v2")
	check(preview_profile.get("id","")=="duskroots_rifthollow_v2","Rifthollow v2 remains available as an inactive development profile")
	var reference_directions: Dictionary = preview_profile.get("character",{}).get("reference_sets",{}).get("default-8-view",{}).get("directions",{})
	var all_references_present := reference_directions.size()==DIRECTIONS.size()
	for direction: String in DIRECTIONS:
		var reference_path := ProjectSettings.globalize_path("res://../"+str(reference_directions.get(direction,""))).simplify_path()
		all_references_present = all_references_present and reference_directions.has(direction) and FileAccess.file_exists(reference_path)
	check(all_references_present,"Inactive v2 reference set resolves every directional sprite")
	check(Contract.safe_resource_path("res://art/2d/characters/player/fixture.png","legacy") and not Contract.safe_resource_path("res://outside.png","legacy") and not Contract.safe_resource_path("res://assets/runtime/../secret.png","approved"),"Status-specific roots reject traversal and out-of-scope paths")
	check(Loader.asset_exists("characters","duskroot_default"),"Legacy player is runtime-compatible through the new loader")
	var frames := Loader.sprite_frames("characters","duskroot_default")
	for state: String in STATES:
		for direction: String in DIRECTIONS:
			var clip := state+"_"+direction
			check(frames.has_animation(clip),"Player exposes registry clip "+clip)
	for direction: String in DIRECTIONS:
		var idle_clip := "idle_"+direction
		check(frames.get_frame_count(idle_clip)>0 and frames.get_frame_texture(idle_clip,0)!=null,"Player idle frame has a valid texture: "+direction)
	check(not frames.get_animation_loop("action_south"),"Legacy action fallback remains a safe one-shot")
	var loader_probe := Loader.new()
	check(not loader_probe.has_method("item_icon_atlas") and not loader_probe.has_method("item_icon_key"),"Removed gameplay item adapters cannot reintroduce retired resource aliases")
	var actor := Actor.new()
	root.add_child(actor)
	check(actor.configure("characters","duskroot_default"),"Generated asset actor renders the registry player")
	await physics_frame
	check(actor.visual!=null and actor.visual.animation=="idle","Generated asset actor starts on the runtime idle alias")
	actor.queue_free()
	var player := Player.new()
	root.add_child(player)
	await physics_frame
	check(player.visual!=null and player.visual_assets_ready and player.visual.visible and player.visual.sprite_frames.has_animation("walk_south"),"Real player runtime loads and displays its character through the new asset loader")
	player.queue_free()
	var lab = load("res://scenes/asset_lab.tscn").instantiate()
	root.add_child(lab)
	await physics_frame
	await physics_frame
	check(lab.actor!=null and lab.actor.visual!=null and lab.asset_picker.item_count>0,"Asset Lab uses the real registry-backed actor path")
	check(lab.generation_instructions is TextEdit and lab.generation_asset_id.text=="rifthollow-player-female-v2","Asset Lab exposes direct instructions and the revised female candidate ID")
	check(str(lab.generation_body_preset.get_item_metadata(lab.generation_body_preset.selected))=="feminine-slender","Asset Lab defaults to the binding feminine slender body preset")
	check(str(lab.generation_reference_strategy.get_item_metadata(lab.generation_reference_strategy.selected))=="default-8-view" and not lab.generation_size.editable and int(lab.generation_size.value)==256,"Asset Lab defaults to all eight Rifthollow views and locks the compatible Standard canvas")
	check(lab.review_head_gate is CheckButton and lab.review_body_gate is CheckButton and not lab.review_head_gate.button_pressed and not lab.review_body_gate.button_pressed and lab.promote_button.disabled,"Promotion requires explicit rear-head and all-view body review gates")
	check(lab.generation_token is LineEdit and lab.generation_token.secret and lab.generation_token.text.is_empty(),"Asset Lab API key field starts empty and masked")
	check(lab.generate_live_button.disabled,"Live generation starts fail-closed without key and cost acknowledgement")
	lab.generation_instructions.text = "A quiet field keeper with a crescent rift accent"
	lab.generation_token.text = "test-secret-never-an-argument"
	var live_arguments: PackedStringArray = lab.generation_arguments(true)
	check("--live" in live_arguments and "test-secret-never-an-argument" not in live_arguments,"Asset Lab passes live intent but never the API key as a process argument")
	var body_index := live_arguments.find("--body-preset")
	var reference_index := live_arguments.find("--reference-strategy")
	check(body_index>=0 and live_arguments[body_index+1]=="feminine-slender" and reference_index>=0 and live_arguments[reference_index+1]=="default-8-view","Asset Lab passes the explicit body and eight-view reference contracts")
	lab.generation_token.clear()
	lab.queue_free()
	print("ASSET PIPELINE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
