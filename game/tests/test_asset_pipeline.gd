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
	check(Registry.data().get("assets",{}).size()==95,"95 registry records: the archived old player is replaced by the Rifthollow")
	check(Registry.active_asset("player")=="rifthollow" and not Registry.data().get("assets",{}).has("characters:duskroot_default"),"The Blender-pipeline Rifthollow is the active player; the old player is archived")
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
	check(Loader.asset_exists("characters","rifthollow"),"Rifthollow player is runtime-compatible through the loader")
	var frames := Loader.sprite_frames("characters","rifthollow")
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
	check(actor.configure("characters","rifthollow"),"Generated asset actor renders the registry player")
	await physics_frame
	check(actor.visual!=null and actor.visual.animation=="idle","Generated asset actor starts on the runtime idle alias")
	actor.queue_free()
	var player := Player.new()
	root.add_child(player)
	await physics_frame
	check(player.visual!=null and player.visual_assets_ready and player.visual.visible and player.visual.sprite_frames.has_animation("walk_south"),"Real player runtime loads and displays its character through the new asset loader")
	player.queue_free()
	print("ASSET PIPELINE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
