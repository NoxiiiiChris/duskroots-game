extends SceneTree
## Hostile Slime loop in the real start scene: spawn, chase, telegraphed
## attack damages the player, punches defeat it, cooldown blocks respawn.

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

func teleport(app: Node, target: Vector3) -> void:
	app.player.position = target
	app.last_safe_position = target
	app.player.velocity = Vector3.ZERO

func run() -> void:
	var seed := WorldSeed.create("1")
	check(MobDirector.spawn_for(seed,ChunkCoord.create(3,2))==MobDirector.spawn_for(seed,ChunkCoord.create(3,2)),"Spawn derivation is deterministic")
	var spawn := {}
	for radius in range(1,6):
		for x in range(-radius,radius+1):
			for y in range(-radius,radius+1):
				var candidate := MobDirector.spawn_for(seed,ChunkCoord.create(x,y))
				if spawn.is_empty() and not candidate.is_empty() and Vector2(candidate.x,candidate.z-5.0).length()>MobDirector.START_CLEARING:
					spawn = candidate
	check(not spawn.is_empty() and spawn.element in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS and spawn.size in SlimeBrain.SIZES,"A valid slime spawn exists near the start")
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.session.save_enabled = false
	app.begin()
	check(await wait_until(func(): return app.world_ready,12.0),"World ready")
	var mobs: MobDirector = app.mobs
	teleport(app,Vector3(spawn.x+4.0,app.player.position.y,spawn.z))
	check(await wait_until(func(): return mobs.brains.has(spawn.spawn_id),10.0),"Slime spawns when its chunk becomes resident")
	var brain: SlimeBrain = mobs.brains.get(spawn.spawn_id)
	if brain==null:
		finish(app)
		return
	check(brain.entity.faction_id=="hostile" and brain.entity.primary_element==spawn.element,"Slime entity carries deterministic element and faction")
	# Terraces: stand beside the slime on its own step so it can reach the player.
	var world: GeneratedWorld = app.world_root
	var home: Vector3 = brain.motion.global_position
	var home_level: int = world.cell_at(home.x,home.z).get("level",0)
	# A clear line matters too: no rock or cliff rail between the two.
	var space := world.get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3(2.5,0,0),Vector3(-2.5,0,0),Vector3(0,0,2.5),Vector3(0,0,-2.5),Vector3(1.8,0,1.8),Vector3(-1.8,0,1.8),Vector3(1.8,0,-1.8),Vector3(-1.8,0,-1.8)]:
		var cell := world.cell_at(home.x+offset.x,home.z+offset.z)
		var line := PhysicsRayQueryParameters3D.create(home+Vector3.UP*0.3,home+offset+Vector3.UP*0.3,PhysicsLayers.CLIFFS|PhysicsLayers.SOLID_PROPS)
		if cell.get("kind","")=="ground" and cell.level==home_level and space.intersect_ray(line).is_empty():
			teleport(app,home+offset+Vector3.UP*0.1)
			break
	check(await wait_until(func(): return brain.state==SlimeBrain.State.CHASE,4.0),"Slime notices the player and chases")
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	var before := vitals.health
	var closest := [INF]
	var track := func() -> bool:
		var d: float = Vector2(brain.motion.global_position.x-app.player.global_position.x,brain.motion.global_position.z-app.player.global_position.z).length()
		closest[0] = minf(closest[0],d)
		return vitals.health<before
	var attacked: bool = await wait_until(track,8.0)
	var blocker := "none"
	if not attacked:
		var ray := PhysicsRayQueryParameters3D.create(brain.motion.global_position+Vector3.UP*0.3,app.player.global_position+Vector3.UP*0.3,PhysicsLayers.CLIFFS|PhysicsLayers.SOLID_PROPS)
		var hit: Dictionary = app.world_root.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty(): blocker = "%s at %s" % [(hit.collider as Node).get_path(),hit.position]
	check(attacked,"Telegraphed slime attack damages the player through the authority: closest %.2f, slime %s, player %s, blocker %s" % [closest[0],brain.motion.global_position,app.player.global_position,blocker])
	check(closest[0]>0.7,"Slime body never overlaps the player while attacking: "+str(closest[0]))
	check(brain.motion.visual.billboard==BaseMaterial3D.BILLBOARD_FIXED_Y and brain.motion.visual.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and brain.motion.sun_shadow!=null and brain.motion.sun_shadow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"Slime is an upright sprite casting the sun shadow")
	check(app.hud.bars[0].value<1.0,"HUD health bar projects the damage")
	var hits := 0
	# The Rifthollow has no punch clips yet (user decision 2026-09-24): the click
	# fails closed, and the same hit authority is exercised directly.
	var can_punch: bool = app.player.visual.sprite_frames.has_animation("punch_left_south")
	if not can_punch:
		check(not app.player.start_punch(brain.motion.global_position-app.player.global_position) and not app.player.attack_active,"Punch fails closed without punch clips")
	while brain.state!=SlimeBrain.State.DEAD and hits<20:
		await physics_frame
		if app.player.attack_active or not is_instance_valid(brain): continue
		var toward: Vector3 = brain.motion.global_position-app.player.global_position
		if can_punch:
			if app.player.start_punch(toward): hits += 1
		else:
			mobs._on_player_attack("left",app.player.facing_for_world_direction(toward))
			hits += 1
		await create_timer(0.5).timeout
	check(brain.state==SlimeBrain.State.DEAD and hits>=2,"Punches defeat the slime ("+str(hits)+" hits)")
	check(await wait_until(func(): return not mobs.brains.has(spawn.spawn_id),4.0),"Defeated slime despawns after its death animation")
	check(mobs.defeated_until.has(spawn.spawn_id) and mobs.spawn_generation.get(spawn.spawn_id)==1,"Defeat starts the respawn cooldown with a new entity generation")
	var coord := ChunkRuntimeCoordinator.coord_for_position(Vector3(spawn.x,0,spawn.z))
	mobs._on_chunk_resident(ChunkRuntimeCoordinator.key_for(coord),coord)
	check(not mobs.brains.has(spawn.spawn_id),"Cooldown blocks immediate respawn")
	app.session.world.damage_player("local",9999.0)
	await physics_frame
	await physics_frame
	check(vitals.alive() and vitals.health==vitals.health_max and app.player.position.distance_to(app.world_root.spawn_point())<0.5,"Defeated player wakes at the start with full health")
	finish(app)

func finish(app: Node) -> void:
	app.queue_free()
	await process_frame
	print("SLIME COMBAT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
