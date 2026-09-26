extends SceneTree
## Friendly Moosling loop in the real start scene: curious approach, trust
## from calm proximity, taming with interact, following the player.

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func wait_until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec()+int(seconds*1000.0)
	while not condition.call() and Time.get_ticks_msec()<deadline: await physics_frame
	return condition.call()

func press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func run() -> void:
	var seed := WorldSeed.create("1")
	var starter := MobDirector.moosling_for(seed,ChunkRuntimeCoordinator.coord_for_position(MobDirector.STARTER_MOOSLING))
	check(not starter.is_empty() and starter.element in ["nature","moon","star"],"Starter Moosling is always spawned near the start")
	check(MobDirector.moosling_for(seed,ChunkCoord.create(9,4))==MobDirector.moosling_for(seed,ChunkCoord.create(9,4)),"Moosling spawn derivation is deterministic")
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.begin()
	app.session.save_enabled = false
	# Terrain v2 moves the starter onto open ground near the terrain-aware spawn.
	var starter_at: Vector3 = app.mobs.starter_position()
	starter = MobDirector.moosling_for(seed,ChunkRuntimeCoordinator.coord_for_position(starter_at),starter_at)
	check(await wait_until(func(): return app.world_ready and app.mobs.mooslings.has(starter.spawn_id),12.0),"Starter Moosling exists once the world is ready")
	var moosling: Moosling = app.mobs.mooslings.get(starter.spawn_id)
	if moosling==null:
		finish(app)
		return
	check(WorldSpriteLight.lit_like_ground(moosling.visual.material_override) and not moosling.visual.shaded and moosling.visual.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and moosling.get_node("SunShadow").cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and not moosling.has_node("BlobShadow"),"Moosling is lit like the ground (dark at night) and casts the sun shadow, no blob")
	var frames := moosling.visual.sprite_frames
	var all_clips := true
	for clip in ["idle","walk","flee","curious","tame"]:
		for direction in OctantFacing.DIRECTIONS:
			all_clips = all_clips and frames.has_animation(clip+"_"+direction)
	check(all_clips and not frames.get_animation_loop("tame_south") and frames.get_animation_loop("walk_south"),"Moosling renders eight directions and the rebuild clips (tame is one-shot)")
	check(moosling.visual.material_override!=null and moosling.visual.material_override.next_pass!=null,"Moosling cracks glow through the lit crack pass plus the halo pass")
	# Same terrace: the starter stands in an open 5x5-cell patch.
	app.player.position = Vector3(moosling.global_position.x-3.5,moosling.global_position.y+0.1,moosling.global_position.z)
	app.last_safe_position = app.player.position
	check(await wait_until(func(): return moosling.state==Moosling.State.CURIOUS,6.0),"Moosling becomes curious about the calm player")
	check(await wait_until(func(): return moosling._player_distance()<=Moosling.COMFORT_DISTANCE+0.4,10.0),"Curious Moosling approaches to a comfortable distance")
	check(not moosling.tame(),"Moosling cannot be tamed before it trusts the player")
	check(await wait_until(func(): return moosling.can_be_tamed(),Moosling.TRUST_NEEDED+4.0),"Calm proximity builds enough trust")
	check(moosling.prompt.visible,"Interact prompt shows when taming is possible")
	await press("interact")
	check(moosling.is_tamed() and app.mobs.companion==moosling and moosling.entity.faction_id=="player_companion","Interact tames the Moosling as the active companion")
	check(await wait_until(func(): return moosling.visual.animation.begins_with("tame_"),1.0),"Taming plays the one-shot joy jump")
	check(await wait_until(func(): return not moosling.tame_playing,3.0),"The joy jump ends and the companion carries on")
	var start: Vector3 = app.player.position
	app.player.position = start+Vector3(10,0,0)
	app.last_safe_position = app.player.position
	check(await wait_until(func(): return moosling._player_distance()<=Moosling.FOLLOW_FAR,6.0),"Companion follows the player")
	# Persistence: the tamed companion lives in the authority state and returns after a load.
	var saved: Dictionary = app.session.world.companion()
	check(saved.get("spawn_id","")==starter.spawn_id,"Tamed companion is recorded in the save state")
	app.session.world.state = app.session.world.state.duplicate(true)
	app.mobs.reload_from_authority()
	await physics_frame
	var restored: Moosling = app.mobs.companion
	check(restored!=null and restored!=moosling and restored.is_tamed() and restored.entity.entity_id==starter.spawn_id and not app.mobs.mooslings.has(starter.spawn_id),"Loaded session restores the companion without a wild duplicate")
	check(await wait_until(func(): return restored._player_distance()<=Moosling.FOLLOW_FAR,6.0),"Restored companion follows the player")
	finish(app)

func finish(app: Node) -> void:
	app.queue_free()
	await process_frame
	print("MOOSLING COMPANION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
