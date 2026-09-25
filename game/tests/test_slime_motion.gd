extends SceneTree
## SlimeMotion contract (Slime v3 from the Blender pixel pipeline, 2026-09-25):
## eight directions, library.json timing on the 10 fps grid, game-driven height,
## attack events exactly once, hurt/spawn one-shots, death holds the puddle.
var checks := 0
var failures: Array[String] = []
var stage: Node3D
var actor: SlimeMotion
var target := Node3D.new()
var hit_count := 0

func _initialize() -> void:
	call_deferred("run")

func verify(condition: bool,message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func reset() -> void:
	actor.global_position = Vector3.ZERO
	actor.dead = false
	actor.falling_after_death = false
	actor.height_px = 0
	actor.attack_pending = false
	actor.moving = false
	actor.paused = false
	actor.begin("idle")
	actor.set_physics_process(false)
	actor.locomotion_enabled = false
	actor.contact_targets = [target]
	actor.desired_direction = Vector3.RIGHT
	target.global_position = Vector3(.2,0,0)
	hit_count = 0

func run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	actor = SlimeMotion.new()
	stage.add_child(actor)
	stage.add_child(target)
	actor.contact_hit.connect(func(_t: Node3D): hit_count += 1)
	actor.set_physics_process(false)
	await physics_frame
	var data := actor.data
	verify(data.directions.size()==8,"eight directions")
	for direction: String in OctantFacing.DIRECTIONS:
		verify(direction in data.directions,"library covers octant "+direction)
	verify(Vector2(data.frame_size[0],data.frame_size[1])==Vector2(96,96) and Vector2(data.pivot[0],data.pivot[1])==Vector2(48,72),"96x96 frames, pivot 48,72")
	var expected := {"idle":6,"walk":8,"attack":11,"death":8,"hurt":3,"spawn":5}
	verify(actor.visual.sprite_frames.get_animation_names().size()==48,"exactly 48 clips (6 x 8 directions)")
	var frame_count := 0
	for clip: String in expected:
		verify(data.timing_ms[clip].size()==expected[clip],"pose count: "+clip)
		for t in data.timing_ms[clip]: verify(int(t)%100==0,"10 fps grid: "+clip)
		for direction: String in data.directions:
			var name := clip+"_"+direction
			var frames: SpriteFrames = actor.visual.sprite_frames
			verify(frames.has_animation(name),"clip exists: "+name)
			verify(frames.get_animation_loop(name)==(clip in ["idle","walk"]),"loop: "+name)
			verify(frames.get_frame_count(name)==expected[clip],"frame count: "+name)
			for i in frames.get_frame_count(name):
				frame_count += 1
				verify(frames.get_frame_texture(name,i).get_size()==Vector2(96,96),"canvas: "+name)
				verify(is_equal_approx(frames.get_frame_duration(name,i)/frames.get_animation_speed(name)*1000,float(data.timing_ms[clip][i])),"timing: "+name)
	verify(frame_count==328,"328 native frames loaded")
	verify(actor.eye_material.shader.resource_path.ends_with("dr_creature_palette_ramp.gdshader"),"palette ramp shader")
	reset()
	for dir: Vector3 in [Vector3.RIGHT,Vector3(1,0,1),Vector3.BACK,Vector3(-1,0,1),Vector3.LEFT,Vector3(-1,0,-1),Vector3.FORWARD,Vector3(1,0,-1)]:
		actor.update_facing(dir)
		actor.render_pose()
		verify(actor.visual.animation==StringName("idle_"+actor.facing),"facing renders its own clip: "+actor.facing)
	var seen := {}
	for i in 16:
		actor.update_facing(Vector3(cos(i*TAU/16.0),0,sin(i*TAU/16.0)))
		seen[actor.facing] = true
	verify(seen.size()==8,"all eight octants reachable")
	reset()
	var die_on_contact := func(_target: Node3D): actor.kill()
	actor.contact_hit.connect(die_on_contact)
	actor.request_attack(Vector3.RIGHT)
	actor.advance(.9)
	verify(actor.dead and actor.falling_after_death,"death inside contact callback stops attack immediately")
	verify(not actor.marker_log.has("recovery_end"),"no later attack marker after lethal contact callback")
	actor.contact_hit.disconnect(die_on_contact)
	reset()
	actor.request_walk(Vector3.RIGHT)
	actor.advance(.35)
	var phase := actor.time_ms
	actor.request_walk(Vector3.FORWARD)
	verify(is_equal_approx(phase,actor.time_ms),"direction change preserves phase")
	verify(actor.height_px>0,"walk has visual flight")
	actor.request_walk(Vector3.ZERO)
	verify(actor.state=="walk","stop waits for landing")
	actor.advance(.8)
	verify(actor.state=="idle" and is_zero_approx(actor.height_px),"stop lands then idles")
	reset()
	actor.request_walk(Vector3.RIGHT)
	actor.advance(.35)
	verify(actor.request_attack(Vector3.FORWARD),"attack accepted while walk flies")
	verify(actor.state=="walk" and actor.attack_pending,"attack waits for contact")
	actor.advance(.35)
	verify(actor.state=="attack","attack begins at contact")
	var committed := actor.committed_direction
	verify(not actor.request_attack(Vector3.LEFT),"busy attack not restarted")
	actor.request_walk(Vector3.LEFT)
	verify(actor.committed_direction==committed,"attack direction stays locked")
	for delta in [.016,1.3]:
		reset()
		actor.request_attack(Vector3.RIGHT)
		var total := 0.0
		while total<1.2:
			actor.advance(delta)
			total += delta
		verify(hit_count==1,"one target hit with timestep "+str(delta))
		for marker in ["anticipation","takeoff","active_start","impact","active_end","recovery_end"]:
			verify(actor.marker_log.count(marker)==1,"exactly once marker "+marker+" dt="+str(delta))
	reset()
	actor.request_walk(Vector3.RIGHT)
	actor.advance(1.3)
	verify(hit_count==0,"walk never hits")
	# hurt interrupts idle/walk on the ground, never an attack; attacks wait for it
	reset()
	verify(actor.play_hurt() and actor.state=="hurt" and actor.busy(),"hurt interrupts idle")
	verify(actor.request_attack(Vector3.RIGHT) and actor.state=="hurt" and actor.attack_pending,"attack waits for hurt")
	actor.advance(.31)
	verify(actor.state=="attack","attack starts after hurt")
	verify(not actor.play_hurt() and actor.state=="attack","hurt never interrupts an attack")
	reset()
	actor.request_walk(Vector3.RIGHT)
	actor.advance(.35)
	verify(not actor.play_hurt(),"no hurt while airborne")
	reset()
	actor.play_spawn()
	verify(actor.state=="spawn" and actor.busy(),"spawn plays")
	actor.advance(.69)
	verify(actor.state=="spawn","spawn lasts 700 ms")
	actor.advance(.02)
	verify(actor.state=="idle" and not actor.busy(),"spawn hands over to idle")
	var last_death: int = data.timing_ms.death.size()-1
	for mode in ["idle","walk","attack"]:
		reset()
		if mode=="walk": actor.request_walk(Vector3.RIGHT)
		elif mode=="attack": actor.request_attack(Vector3.RIGHT)
		actor.advance(.50)
		var before := actor.height_px
		actor.kill()
		verify(actor.dead and not actor.attack_pending,"immediate logical death: "+mode)
		verify(not actor.register_hit(target),"no damage after death: "+mode)
		verify(is_equal_approx(actor.height_px,before),"death does not teleport down: "+mode)
		actor.advance(.016)
		if before>0: verify(actor.height_px>0 and actor.height_px<before,"controlled fall: "+mode)
		actor.advance(1.0)
		actor.advance(2.0)
		verify(actor.state=="death" and actor.visual.frame==last_death,"death holds puddle: "+mode)
		actor.advance(5.0)
		verify(actor.visual.frame==last_death,"death cannot revive: "+mode)
	reset()
	actor.locomotion_enabled = true
	actor.request_walk(Vector3.RIGHT)
	actor.advance(.15)
	verify(actor.position.length()<.001,"no sliding during walk preparation")
	actor.advance(.2)
	verify(actor.position.x>.1,"movement concentrated in flight")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.1,3,4)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(.8,1,0)
	stage.add_child(wall)
	await physics_frame
	reset()
	actor.locomotion_enabled = true
	actor.request_attack(Vector3.RIGHT)
	actor.advance(1.1)
	verify(actor.position.x<.4,"visual hop cannot pass wall")
	print(JSON.stringify({"checks":checks,"failures":failures}))
	stage.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
