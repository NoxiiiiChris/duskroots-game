extends SceneTree
## Pull-up and glide review (movement package II, review tool, not a test):
## the real game at noon on grass with the clips of runtime v7 and every
## movement mode unlocked. A block is raised beside the player; the figure
## runs at one of its faces and jumps, and the climb is shot every SHOT_EVERY
## frames (60 a second with --fixed-fps 60, whatever the physics rate; the
## figure keeps each pose where the body began it, user pick 2026-10-25):
##   climb_<tier>_<side>  tier low (1.5 m) or high (2.5 m), side the
##   world axis the figure runs along (+x, -x, +z, -z: the four wall
##   diagonals on the screen).
## Then the block grows to a tower and the figure glides off it with each
## look (pose set and its lightning, GlideLightning: glide_threads,
## glide_wings) along three headings (se, nw, sw on the screen: the figure
## from its side, its back and its front), at noon and at night, the jump
## key held for HOLD_FRAMES and then let go (the look tears in the air):
##   glide_<look>_<time>_<heading>
## `--glide-only` (after `--`) skips the climbs, `--climb-only` the glides.
## `--fine-frames=<dir>` (review only, user 2026-10-29: more pull-up poses at
## the 100 ms beat) shows the pull-ups with the frames in
## <dir>/fine_<clip>/<direction>/frame_NN.png and their phases, in memory
## only: no asset, registry or file of the game changes.
## `--window-screen=<n>` keeps the capture in a window of 1280x800 on screen
## n, whatever the player's display settings say (a full-screen window on
## macOS stands in a Space of its own, where it is hardly drawn).
## Each run also writes <run>.json: the figure's middle on each shot (its
## share of the picture) and, for a glide, the shots it opened and was let go.
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_pullup_glide.gd [-- --glide-only]
## Writes artifacts/pullup-glide/<run>_<nn>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
## The review's finer pull-ups: their phases over the frames and a frame's
## length (s).
const FINE_ARG := "--fine-frames="
const FINE_PHASES := {"pullup_low":{"grab":[0,1],"pull":[2,5],"mantle":[6,9]},"pullup_high":{"grab":[0,0],"hang":[1,3],"pull":[4,8],"mantle":[9,12]}}
const FINE_FRAME_S := 0.1
const WALL_FACINGS: Array[String] = ["north-east","south-east","south-west","north-west"]
const SCREEN_ARG := "--window-screen="
const WINDOW_SIZE := Vector2i(1280,800)
const BIOME := "grass"
const ZOOM := 12.0
const NOON := 720
const NIGHT := 1380
## The block: half its side (columns), searched this many columns round
## the player with this many free columns round it; an edit raises it by
## at most RAISE steps.
const HALF := 3
const SITE_REACH := 30
const SITE_MARGIN := 4
const SITE_TRIES := 40
const RAISE := 16
const MATERIAL := "stone_brick"
## The climbs: [tier, height (steps)] and the sides run along.
const CLIMBS := [["low",6],["high",10]]
const SIDES := {"px":Vector3.RIGHT,"nx":Vector3.LEFT,"pz":Vector3.BACK,"nz":Vector3.FORWARD}
## The tower glided from (steps), the looks, the times and the headings
## glided along (world; on the screen south-east, north-west, south-west),
## the zoom the glides are shot at.
const TOWER := 40
const LOOKS := ["threads","wings"]
const TIMES := {"noon":NOON,"night":NIGHT}
const HEADINGS := {"se":Vector3.RIGHT,"nw":Vector3.LEFT,"sw":Vector3.BACK}
const GLIDE_ZOOM := 8.0
## The figure starts this far before a face (m) and runs RUN_UP frames
## before it jumps.
const APPROACH := 0.9
const RUN_UP := 4
const SHOT_EVERY := 3
const CLIMB_FRAMES := 120
const GLIDE_FRAMES := 480
## The jump key is let go after this many frames of a glide (the look tears
## in the air), and a glide is shot every GLIDE_SHOT_EVERY frames.
const HOLD_FRAMES := 300
const GLIDE_SHOT_EVERY := 3
const SETTLE_FRAMES := 40

var app: Node
var world: GeneratedWorld
var serial := 0
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/pullup-glide")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	_windowed()
	if not await CoverSpot.start_in(self,app,BIOME):
		push_error("The world did not get ready")
		quit(1)
		return
	world = app.world_root
	_windowed()
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	for actor: Node in get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
		if actor!=app.player: actor.process_mode = Node.PROCESS_MODE_DISABLED
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	app.player.unlocks = MovementUnlocks.all()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(FINE_ARG): _fine_frames(arg.trim_prefix(FINE_ARG))
	# The stage's block is free: no matter, no rift energy.
	world.authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, _matter: Dictionary) -> String: return ""
	var home := TerrainEdits.column_at(app.player.position.x,app.player.position.z)
	var spot: Vector3 = app.player.position
	# A site whose every column takes the block (a prop on one leaves it short).
	var centre := Vector2i.ZERO
	var ground := 0
	var tried: Array[Vector2i] = []
	for attempt in range(SITE_TRIES):
		centre = _site(home,tried)
		tried.append(centre)
		ground = world.authority.height(centre)
		await _raise_to(centre,ground+int(CLIMBS[0][1]))
		if _whole(centre,ground+int(CLIMBS[0][1])): break
		print("site ",centre," not whole, the next")
	print("block at ",centre,", ground ",ground)
	if not "--glide-only" in OS.get_cmdline_user_args():
		for climb: Array in CLIMBS:
			_place(spot)
			for i in range(SETTLE_FRAMES): await physics_frame
			await _raise_to(centre,ground+int(climb[1]))
			for side: String in SIDES:
				await _climb("climb_%s_%s" % [climb[0],side],centre,ground,SIDES[side])
	if "--climb-only" in OS.get_cmdline_user_args():
		quit(0)
		return
	_place(spot)
	for i in range(SETTLE_FRAMES): await physics_frame
	await _raise_to(centre,ground+TOWER)
	app.zoom_target = GLIDE_ZOOM
	app.camera.size = GLIDE_ZOOM
	for time: String in TIMES:
		app.session.world.state.minute = TIMES[time]
		for look: String in LOOKS:
			app.player.glide.look = look
			for heading: String in HEADINGS:
				await _glide("glide_%s_%s_%s" % [look,time,heading],centre,ground+TOWER,HEADINGS[heading])
	quit(0)

## The nearest block site round `home` not in `tried`: level, unblocked
## ground.
func _site(home: Vector2i, tried: Array[Vector2i]) -> Vector2i:
	for ring in range(HALF+SITE_MARGIN,SITE_REACH):
		for z in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(z))!=ring: continue
				var centre := home+Vector2i(x,z)
				if centre in tried: continue
				var level := world.authority.height(centre)
				var free := true
				for dz in range(-HALF-SITE_MARGIN,HALF+SITE_MARGIN):
					for dx in range(-HALF-SITE_MARGIN,HALF+SITE_MARGIN):
						if world.authority.height(centre+Vector2i(dx,dz))!=level: free = false
				# Props the authority does not report here refuse the raise: the
				# caller tries the next site then.
				if free: return centre
	return home+Vector2i(-10,0)

## Whether every column of the block stands at `level`.
func _whole(centre: Vector2i, level: int) -> bool:
	for z in range(-HALF,HALF):
		for x in range(-HALF,HALF):
			if world.authority.height(centre+Vector2i(x,z))!=level: return false
	return true

## Raises (or lowers) the block's columns to `level`, RAISE steps an edit.
func _raise_to(centre: Vector2i, level: int) -> void:
	var now := world.authority.height(centre)
	while now!=level:
		now = mini(now+RAISE,level) if level>now else level
		var targets := []
		for z in range(-HALF,HALF):
			for x in range(-HALF,HALF): targets.append([centre.x+x,centre.y+z,now])
		serial += 1
		var result: Dictionary = world.submit_edit({"intent_id":"pullup_glide:%d" % serial,"actor":"local","op":"set","center":[centre.x,centre.y],"size":1,
			"style":"hard","base_revision":world.authority.revision(),"targets":targets,"fit":"fill","material":MATERIAL})
		print("block to ",now,": ",result.ok," ",result.get("reason",""))
		while not world.jobs_idle(): await process_frame
	for i in range(SETTLE_FRAMES): await physics_frame

## The figure runs at the block's face against `heading` and jumps; shot
## until it stands on top.
func _climb(run: String, centre: Vector2i, ground: int, heading: Vector3) -> void:
	(app.session.world as DuskrootWorld).rest("local")
	var middle := Vector3((float(centre.x))*TerrainEdits.COLUMN_METRES,float(ground)*TerrainEdits.STEP_METRES,(float(centre.y))*TerrainEdits.COLUMN_METRES)
	var start := middle-heading*(float(HALF)*TerrainEdits.COLUMN_METRES+APPROACH)
	_place(start)
	for i in range(SETTLE_FRAMES): await physics_frame
	_press(heading)
	# The jump goes in right after a physics tick (pushed between two ticks
	# of the 30 Hz physics it can be missed).
	for i in range(RUN_UP): await physics_frame
	var event := InputEventAction.new()
	event.action = "jump"
	event.pressed = true
	root.push_input(event)
	var began := Engine.get_process_frames()
	var shots := 0
	var marks := {"figure":[]}
	while Engine.get_process_frames()-began<CLIMB_FRAMES:
		await process_frame
		if app.player.ledge.climbs>0 and not app.player.ledge.active(): _release()
		if int(Engine.get_process_frames()-began)>=shots*SHOT_EVERY:
			(marks.figure as Array).append(_seen())
			await _shoot("%s_%02d" % [run,shots])
			shots += 1
	_release()
	_write_marks(run,marks)
	print("%s: %d climbs, at %s" % [run,app.player.ledge.climbs,app.player.position])
	app.player.ledge.climbs = 0

## The figure runs off the tower's top along `heading`, the jump key held
## for HOLD_FRAMES.
func _glide(run: String, centre: Vector2i, level: int, heading: Vector3) -> void:
	(app.session.world as DuskrootWorld).rest("local")
	var middle := Vector3(float(centre.x)*TerrainEdits.COLUMN_METRES,float(level)*TerrainEdits.STEP_METRES,float(centre.y)*TerrainEdits.COLUMN_METRES)
	var top := middle+heading*(float(HALF)*TerrainEdits.COLUMN_METRES-APPROACH)
	_place(top)
	for i in range(SETTLE_FRAMES): await physics_frame
	_press(heading)
	# The jump goes in right after a physics tick (pushed between two ticks
	# of the 30 Hz physics it can be missed).
	for i in range(RUN_UP): await physics_frame
	var event := InputEventAction.new()
	event.action = "jump"
	event.pressed = true
	root.push_input(event)
	Input.action_press("jump")
	var began := Engine.get_process_frames()
	var shots := 0
	# The shots the glide opened and was let go at (the review page's stills).
	var marks := {"open":-1,"release":-1,"figure":[]}
	while Engine.get_process_frames()-began<GLIDE_FRAMES:
		await process_frame
		if Engine.get_process_frames()-began==HOLD_FRAMES:
			Input.action_release("jump")
			marks.release = shots
		if app.player.glide.active and int(marks.open)<0: marks.open = shots
		if int(Engine.get_process_frames()-began)>=shots*GLIDE_SHOT_EVERY:
			(marks.figure as Array).append(_seen())
			await _shoot("%s_%03d" % [run,shots])
			shots += 1
	_release()
	print("%s: %d shots, view %s, picture %s" % [run,shots,root.get_visible_rect().size,root.get_texture().get_size()])
	_write_marks(run,marks)
	print("%s: glided %d, at %s" % [run,app.player.glide.opened,app.player.position])

## The capture in a window on the screen `--window-screen` names (none: as
## the settings have it).
func _windowed() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with(SCREEN_ARG): continue
		var screen := clampi(int(arg.trim_prefix(SCREEN_ARG)),0,DisplayServer.get_screen_count()-1)
		root.mode = Window.MODE_WINDOWED
		root.current_screen = screen
		root.size = WINDOW_SIZE
		var usable := DisplayServer.screen_get_usable_rect(screen)
		root.position = usable.position+(usable.size-WINDOW_SIZE)/2

## Where the figure's middle is on the shot (its share of the picture).
func _seen() -> Array:
	var seen: Vector2 = app.camera.unproject_position(app.player.global_position+Vector3.UP)/root.get_visible_rect().size
	return [seen.x,seen.y]

func _write_marks(run: String, marks: Dictionary) -> void:
	var file := FileAccess.open("%s/%s.json" % [directory,run],FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(marks))

## The review's finer pull-ups (`--fine-frames=<dir>`): the player's pull-up
## animations get the frames in `dir` at FINE_FRAME_S each and the registry
## entry, in memory, their phases.
func _fine_frames(dir: String) -> void:
	var frames: SpriteFrames = app.player.visual.sprite_frames
	var phases: Dictionary = AssetCatalog.entry("characters",app.player.CHARACTER_ID).get("clip_phases",{})
	for clip: String in FINE_PHASES:
		phases[clip] = FINE_PHASES[clip]
		for facing: String in WALL_FACINGS:
			var animation := "%s_%s" % [clip,facing]
			var speed := frames.get_animation_speed(animation)
			frames.clear(animation)
			var index := 0
			while FileAccess.file_exists("%s/fine_%s/%s/frame_%02d.png" % [dir,clip,facing,index]):
				var image := Image.load_from_file("%s/fine_%s/%s/frame_%02d.png" % [dir,clip,facing,index])
				frames.add_frame(animation,ImageTexture.create_from_image(image),FINE_FRAME_S*speed)
				index += 1
			print("fine frames: %s %d" % [animation,index])

func _place(at: Vector3) -> void:
	_release()
	app.player.reset_local_animation_state()
	app.player.position = at
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = at

## Presses the move keys whose screen vector points along the world heading.
func _press(heading: Vector3) -> void:
	var screen := CardinalFacing.world_to_screen(heading.normalized()).normalized()
	if screen.x>0.0: Input.action_press("move_right",screen.x)
	if screen.x<0.0: Input.action_press("move_left",-screen.x)
	if screen.y>0.0: Input.action_press("move_down",screen.y)
	if screen.y<0.0: Input.action_press("move_up",-screen.y)

func _release() -> void:
	for action: String in ["move_left","move_right","move_up","move_down","jump"]: Input.action_release(action)

func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [directory,shot])
