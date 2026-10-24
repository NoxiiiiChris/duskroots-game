extends SceneTree
## Moosling review captures (not a test): real app, streamed world, fixed time.
## A row of posed Mooslings next to the player shows each clip frame by frame
## (or all eight directions) at noon, evening and night.
## Usage: Godot --path game --script res://tests/capture_moosling_review.gd -- [tag]
## Writes artifacts/moosling-review/<tag>_<shot>.png (1280x720) and _crop.png (x2).

const SHOTS := [
	{"name":"glow_ab_night","minute":1380,"clip":"idle","dirs":["south"],"frames":[0],"glow_ab":true},
	{"name":"ab_noon","minute":720,"clip":"idle","dirs":["south"],"frames":[0],"ab":true},
	{"name":"ab_night","minute":1380,"clip":"idle","dirs":["south"],"frames":[0],"ab":true},
	{"name":"idle_dirs_noon","minute":720,"clip":"idle","dirs":["south","south-east","east","north-east","north","north-west","west","south-west"],"frames":[0]},
	{"name":"walk_se_noon","minute":720,"clip":"walk","dirs":["south-east"],"frames":[0,1,2,3,4,5]},
	{"name":"trot_se_noon","minute":720,"clip":"trot","dirs":["south-east"],"frames":[0,1,2,3]},
	{"name":"tame_s_noon","minute":720,"clip":"tame","dirs":["south"],"frames":[0,1,2,3,4,5,6]},
	{"name":"flee_e_noon","minute":720,"clip":"flee","dirs":["east"],"frames":[0,1,2,3]},
	{"name":"sprint_e_noon","minute":720,"clip":"sprint","dirs":["east"],"frames":[0,1,2,3]},
	{"name":"curious_s_noon","minute":720,"clip":"curious","dirs":["south"],"frames":[0,1,2,3,4,5,6,7]},
	{"name":"idle_dirs_evening","minute":1110,"clip":"idle","dirs":["south","south-east","east","north-east","north","north-west","west","south-west"],"frames":[0]},
	{"name":"idle_dirs_night","minute":1380,"clip":"idle","dirs":["south","south-east","east","north-east","north","north-west","west","south-west"],"frames":[0]},
]
## Framing for the 0.9 m Moosling (2026-09-29 size check; was 1.35 / 11 / 1.9
## for the old ~1.4 m sprite).
const SPACING := 0.71
const CAMERA_SIZE := 7.0
const CROP_LIFT := 1.22

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var tag := "review"
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"): tag = argument
	root.size = Vector2i(1280,720)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	for i in range(600):
		await process_frame
		if app.world_ready: break
	var directory := ProjectSettings.globalize_path("res://../artifacts/moosling-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.player.controls_enabled = false
	app.zoom_target = CAMERA_SIZE
	app.camera.size = CAMERA_SIZE
	for i in range(30): await process_frame
	var basis: Basis = app.camera.global_transform.basis
	var right := Vector3(basis.x.x,0.0,basis.x.z).normalized()
	var toward := Vector3(basis.z.x,0.0,basis.z.z).normalized()
	var world = app.mobs.world
	# Only the posed review row: the wild Mooslings stay out of the shots.
	for wild in app.mobs.mooslings.values():
		wild.visible = false
		wild.set_physics_process(false)
	var row: Array[Moosling] = []
	for i in range(8):
		var moosling := Moosling.new()
		moosling.name = "Review_%d" % i
		app.mobs.add_child(moosling)
		moosling.configure(Entity.create("review@%d" % i,"moosling",1,AncientRegistry.fragment_element("moosling"),"wild",40.0),app.player,world.terrain_ray,i+1)
		moosling.set_physics_process(false)
		row.append(moosling)
	var own_frames := row[0].visual.sprite_frames
	var own_offset := row[0].visual.offset
	for shot: Dictionary in SHOTS:
		app.session.world.state.minute = shot.minute
		var ab: bool = shot.get("ab",false)
		var glow_ab: bool = shot.get("glow_ab",false)
		# A/B: 0 = crack shader, 1 = the same frame unlit (as authored), 2 = old v3 reference image
		# through WorldSpriteLight (generic ground-lit shader)
		var count: int = 3 if ab or glow_ab else maxi(shot.dirs.size(),shot.frames.size())
		var centre: Vector3 = app.player.global_position+toward*2.2
		for i in range(8):
			var moosling := row[i]
			moosling.visible = i<count
			if i>=count: continue
			var at := centre+right*(float(i)-float(count-1)*0.5)*SPACING
			var hit: Dictionary = world.terrain_ray(at.x,at.z)
			moosling.global_position = hit.position if not hit.is_empty() else at
			moosling.visual.sprite_frames = own_frames  # the A/B shot swaps in the old reference image
			moosling.visual.offset = own_offset
			if moosling.visual.has_node("WorldSpriteLight"): moosling.visual.get_node("WorldSpriteLight").free()
			moosling.facing = shot.dirs[mini(i,shot.dirs.size()-1)]
			moosling.shown_clip = shot.clip
			moosling.visual.play(shot.clip+"_"+moosling.facing)
			moosling.visual.pause()
			moosling.visual.frame = shot.frames[mini(i,shot.frames.size()-1)]
			moosling.prompt.visible = false
			moosling.visual.material_override = moosling.crack_material if not (ab and i>=1) else null
			# glow A/B: 0 = lit pass + halo, 1 = lit pass only, 2 = plain lit sprite
			moosling.crack_material.next_pass = null if glow_ab and i==1 else moosling.creature_look.passes[1]
			if glow_ab and i==2: moosling.visual.material_override = null
			if ab and i==2:
				var old := SpriteFrames.new()
				old.add_frame("default",load("res://assets/references/creatures/moosling_v3_idle/south.png"))
				moosling.visual.sprite_frames = old
				moosling.visual.play("default")
				moosling.visual.offset = Vector2(-56,-10)
				WorldSpriteLight.attach(moosling.visual)  # generic lit world sprite
		for i in range(60): await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = directory+"/"+tag+"_"+shot.name
		image.save_png(path+".png")
		# Crop around the row (feet to antler tips), x2 nearest for pixel review.
		var box := Rect2(app.camera.unproject_position(row[0].global_position),Vector2.ZERO)
		for i in range(count):
			for lift in [0.0,CROP_LIFT]:
				box = box.expand(app.camera.unproject_position(row[i].global_position+Vector3(0,lift,0)))
		box = box.grow(48).intersection(Rect2(Vector2.ZERO,Vector2(image.get_size())))
		var crop := image.get_region(Rect2i(box))
		crop.resize(crop.get_width()*2,crop.get_height()*2,Image.INTERPOLATE_NEAREST)
		crop.save_png(path+"_crop.png")
		print("Captured ",path)
	quit()
