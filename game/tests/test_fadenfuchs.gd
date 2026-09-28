extends SceneTree
## Wild Fadenfuchs in the real start scene: deterministic rare spawns with an
## element per individual and 30 % juveniles, the rebuilt clips in eight
## directions, thread glow, curiosity, resting (sit/sleep enter -> loop ->
## stand up) and the pounce. Taming is a later mechanic (no tame/follow yet).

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

func run() -> void:
	var seed := WorldSeed.create("1")
	check(MobDirector.fadenfuchs_for(seed,ChunkCoord.create(9,4))==MobDirector.fadenfuchs_for(seed,ChunkCoord.create(9,4)),"Fadenfuchs spawn derivation is deterministic")
	var spawns := 0
	var juveniles := 0
	var elements := {}
	for x in range(-40,40):
		for y in range(-40,40):
			var spawn := MobDirector.fadenfuchs_for(seed,ChunkCoord.create(x,y))
			if spawn.is_empty(): continue
			spawns += 1
			juveniles += 1 if spawn.juvenile else 0
			elements[spawn.element] = true
	var share := float(spawns)/6400.0
	check(share>0.06 and share<0.10,"Fadenfuchs spawns in about 8 %% of the chunks (%.3f)" % share)
	check(absf(float(juveniles)/float(spawns)-0.3)<0.05,"About 30 %% of the foxes are juveniles (%d of %d)" % [juveniles,spawns])
	check(elements.size()>=5,"Foxes carry different elements (%s)" % ", ".join(elements.keys()))
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.begin()
	app.session.save_enabled = false
	check(await wait_until(func(): return app.world_ready,12.0),"World is ready")
	var world = app.mobs.world
	for wild in app.mobs.foxes.values(): wild.queue_free()
	app.mobs.foxes.clear()
	var at: Vector3 = app.player.global_position+Vector3(9.0,0.0,0.0)
	var hit: Dictionary = world.terrain_ray(at.x,at.z)
	var fox := Fadenfuchs.new()
	fox.configure(Entity.create("fadenfuchs@test","fadenfuchs",1,"frost","wild",40.0),app.player,app.mobs.ground,7)
	app.mobs.add_child(fox)
	fox.global_position = hit.position if not hit.is_empty() else at
	fox.home = fox.global_position
	var cub := Fadenfuchs.new()
	cub.configure(Entity.create("fadenfuchs@cub","fadenfuchs",1,"flame","wild",40.0),app.player,app.mobs.ground,9,true)
	app.mobs.add_child(cub)
	cub.global_position = fox.global_position+Vector3(0,0,30)
	cub.home = cub.global_position
	await physics_frame
	var frames := fox.visual.sprite_frames
	var all_clips := true
	for part in ["idle","walk","flee","curious","sit_enter","sit_loop","sleep_enter","sleep_loop","jump","fall","pounce","attack","tame"]:
		for direction in OctantFacing.DIRECTIONS:
			all_clips = all_clips and frames.has_animation(part+"_"+direction)
	check(all_clips,"Fadenfuchs renders eight directions and every clip (sit/sleep split into enter and loop)")
	check(frames.get_animation_loop("sit_loop_east") and not frames.get_animation_loop("sit_enter_east") and not frames.get_animation_loop("pounce_east"),"Rest loops loop; enter and pounce are one-shots")
	check(WorldSpriteLight.lit_like_ground(fox.visual.material_override) and not fox.visual.shaded and fox.visual.material_override.next_pass!=null,"Fadenfuchs is lit like the ground; the threads glow through the lit pass plus the halo")
	check(Vector3(fox.crack_material.get_shader_parameter("crack_colour"))==Fadenfuchs.THREAD_COLOUR,"The glow band is the cream thread colour")
	check(cub.data.get("variant","")=="juvenile" and cub.visual.sprite_frames.get_frame_texture("idle_south",0).get_size()==Vector2(128,128) and cub.data.pivot_by_direction.south[1]<fox.data.pivot_by_direction.south[1],"Juveniles use their own smaller render")
	# Resting: sit enter -> loop -> stands up again when its time is up.
	app.player.position = fox.global_position+Vector3(-15,0.5,0)
	app.last_safe_position = app.player.position
	fox._start_rest("sit",0.8)
	check(await wait_until(func(): return fox.rest_phase=="loop" and fox.visual.animation.begins_with("sit_loop_"),3.0),"Sitting plays the enter phase, then loops")
	check(await wait_until(func(): return fox.state==Fadenfuchs.State.IDLE,4.0),"The fox stands up (enter phase backwards) after its rest")
	fox._start_rest("sleep",30.0)
	check(await wait_until(func(): return fox.rest_phase=="loop",4.0),"The fox falls asleep")
	# Pounce: one-shot mouse jump that moves the fox a little and lifts the sprite.
	fox.rest_phase = ""
	fox.state = Fadenfuchs.State.IDLE
	var before: Vector3 = fox.global_position
	var lifted := [false]
	fox.pounce_dir = Vector3(1,0,0)
	fox.state = Fadenfuchs.State.POUNCE
	fox._play("pounce",false,true)
	check(await wait_until(func():
		lifted[0] = lifted[0] or fox.visual.position.y>0.1
		return fox.state==Fadenfuchs.State.IDLE,3.0),"The pounce ends back in idle")
	check(lifted[0] and Vector2(fox.global_position.x-before.x,fox.global_position.z-before.z).length()>0.3,"The pounce leaps forward and lifts the sprite")
	# A calm player nearby makes it curious.
	app.player.position = fox.global_position+Vector3(-4.5,0.5,0)
	app.last_safe_position = app.player.position
	check(await wait_until(func(): return fox.state==Fadenfuchs.State.CURIOUS,4.0),"The fox becomes curious about the calm player")
	check(not fox.has_method("tame") and app.mobs.companion==null,"Foxes cannot be tamed yet (later mechanic)")
	# Steps on a synthetic ground: a 0.9 m rise is jumped (jump phases), the
	# drop back down falls (fall clip from its min_height 0.7 m).
	app.player.position = fox.global_position+Vector3(-40,0.5,0)
	app.last_safe_position = app.player.position
	var base_x: float = fox.global_position.x
	var base_y: float = fox.global_position.y
	fox.ground_probe = func(x: float, z: float, _from_y: float) -> Dictionary:
		return {"position":Vector3(x,base_y+(0.9 if x>=base_x+2.0 and x<base_x+5.0 else 0.0),z)}
	fox.state = Fadenfuchs.State.WANDER
	fox.wander_to = fox.global_position+Vector3(3.5,0,0)
	fox.timer = 20.0
	var seen := {"jump":false,"lift":0.0,"fall":false}
	check(await wait_until(func():
		seen.jump = seen.jump or fox.air=="jump"
		seen.lift = maxf(seen.lift,fox.visual.position.y)
		return fox.global_position.x>base_x+2.5 and fox.air=="",5.0),"The fox walks up to the rise")
	check(seen.jump and seen.lift>0.9 and absf(fox.global_position.y-(base_y+0.9))<0.01,"A 0.9 m rise is jumped: the sprite clears it and the fox lands on top")
	fox.state = Fadenfuchs.State.WANDER
	fox.wander_to = Vector3(base_x+7.0,fox.global_position.y,fox.global_position.z)
	fox.home = fox.wander_to
	fox.timer = 20.0
	check(await wait_until(func():
		seen.fall = seen.fall or fox.visual.animation.begins_with("fall_")
		return fox.global_position.x>base_x+5.5 and fox.air=="",5.0),"The fox walks off the ledge")
	check(seen.fall and absf(fox.global_position.y-base_y)<0.01,"Dropping 0.9 m plays the fall clip and lands on the lower ground")
	finish(app)

func finish(app: Node) -> void:
	app.queue_free()
	await process_frame
	print("FADENFUCHS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
