extends SceneTree
## Fadenfuchs review captures (not a test): real app, streamed world, fixed time.
## A row of posed foxes next to the player shows clips frame by frame, all
## eight directions, the elements and adult vs juvenile at noon, evening, night.
## Usage: Godot --path game --script res://tests/capture_fadenfuchs_review.gd -- [tag]
## Writes artifacts/fadenfuchs-review/<tag>_<shot>.png (1280x720) and _crop.png (x2).

const ALL_DIRS := ["south","south-east","east","north-east","north","north-west","west","south-west"]
const ELEMENTS := ["nature","earth","water","flame","frost","sun","moon","star"]
const SHOTS := [
	{"name":"dirs_noon","minute":720,"part":"idle","dirs":ALL_DIRS,"frames":[0]},
	{"name":"dirs_evening","minute":1110,"part":"idle","dirs":ALL_DIRS,"frames":[0]},
	{"name":"dirs_night","minute":1380,"part":"idle","dirs":ALL_DIRS,"frames":[0]},
	{"name":"elements_night","minute":1380,"part":"idle","dirs":["south-east"],"frames":[0],"elements":ELEMENTS},
	{"name":"sizes_noon","minute":720,"part":"idle","dirs":["south-east"],"frames":[0],"juvenile":[false,true,false,true]},
	{"name":"sizes_night","minute":1380,"part":"idle","dirs":["south-east"],"frames":[0],"juvenile":[false,true,false,true]},
	{"name":"walk_se_noon","minute":720,"part":"walk","dirs":["south-east"],"frames":[0,1,2,3,4,5,6,7]},
	{"name":"flee_e_noon","minute":720,"part":"flee","dirs":["east"],"frames":[0,1,2,3,4,5]},
	{"name":"rest_sw_noon","minute":720,"part":"sit_loop","dirs":["south-west"],"frames":[0,1,2,3],"parts":["sit_loop","sit_loop","sleep_loop","sleep_loop"]},
	{"name":"pounce_e_noon","minute":720,"part":"pounce","dirs":["east"],"frames":[0,1,2,3,4,5,6,7,8]},
	{"name":"jump_se_night","minute":1380,"part":"jump","dirs":["south-east"],"frames":[0,1,2,3,4,5,6]},
]
## Framing for the 0.9 m fox (2026-09-29 size check; was 1.3 / 12 / 2.3 for
## the old ~1.9 m sprite). The player crop keeps PLAYER_LIFT.
const SPACING := 0.51
const CAMERA_SIZE := 5.8
const CROP_LIFT := 1.11
const PLAYER_LIFT := 2.2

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
	var directory := ProjectSettings.globalize_path("res://../artifacts/fadenfuchs-review")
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
	# Only the posed review row: wild creatures stay out of the shots.
	for group in [app.mobs.mooslings.values(),app.mobs.foxes.values()]:
		for wild in group:
			wild.visible = false
			wild.set_physics_process(false)
	var rows := {}
	for juvenile in [false,true]:
		var row: Array[Fadenfuchs] = []
		for i in range(9):
			var fox := Fadenfuchs.new()
			fox.name = "Review_%s_%d" % ["juvenile" if juvenile else "adult",i]
			fox.configure(Entity.create("review@%d" % i,"fadenfuchs",1,"frost","wild",40.0),app.player,world.terrain_ray,i+1,juvenile)
			app.mobs.add_child(fox)
			fox.set_physics_process(false)
			fox.visible = false
			row.append(fox)
		rows[juvenile] = row
	for shot: Dictionary in SHOTS:
		app.session.world.state.minute = shot.minute
		var sizes: Array = shot.get("juvenile",[])
		var elements: Array = shot.get("elements",[])
		var count: int = maxi(maxi(shot.dirs.size(),shot.frames.size()),maxi(sizes.size(),elements.size()))
		var centre: Vector3 = app.player.global_position+toward*2.4
		var shown: Array[Fadenfuchs] = []
		for juvenile in [false,true]:
			for fox: Fadenfuchs in rows[juvenile]: fox.visible = false
		for i in range(count):
			var juvenile: bool = sizes[i] if i<sizes.size() else false
			var fox: Fadenfuchs = rows[juvenile][i]
			fox.visible = true
			shown.append(fox)
			var at := centre+right*(float(i)-float(count-1)*0.5)*SPACING
			var hit: Dictionary = world.terrain_ray(at.x,at.z)
			fox.global_position = hit.position if not hit.is_empty() else at
			fox.entity.primary_element = elements[i] if i<elements.size() else "frost"
			fox.facing = shot.dirs[mini(i,shot.dirs.size()-1)]
			fox._apply_pivot()
			var parts: Array = shot.get("parts",[])
			var part: String = parts[i] if i<parts.size() else shot.part
			fox.visual.play(part+"_"+fox.facing)
			fox.visual.pause()
			fox.visual.frame = shot.frames[mini(i,shot.frames.size()-1)]
		for i in range(60): await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = directory+"/"+tag+"_"+shot.name
		image.save_png(path+".png")
		# Crop around the row (paws to tail tip) and the player, x2 nearest.
		var box := Rect2(app.camera.unproject_position(app.player.global_position),Vector2.ZERO)
		box = box.expand(app.camera.unproject_position(app.player.global_position+Vector3(0,PLAYER_LIFT,0)))
		for fox in shown:
			for lift in [0.0,CROP_LIFT]:
				box = box.expand(app.camera.unproject_position(fox.global_position+Vector3(0,lift,0)))
		# unproject_position works in viewport units; the captured image may be larger.
		var to_image: Vector2 = Vector2(image.get_size())/app.camera.get_viewport().get_visible_rect().size
		box = Rect2(box.position*to_image,box.size*to_image)
		box = box.grow(40).intersection(Rect2(Vector2.ZERO,Vector2(image.get_size())))
		var crop := image.get_region(Rect2i(box))
		crop.resize(crop.get_width()*2,crop.get_height()*2,Image.INTERPOLATE_NEAREST)
		crop.save_png(path+"_crop.png")
		print("Captured ",path)
	quit()
