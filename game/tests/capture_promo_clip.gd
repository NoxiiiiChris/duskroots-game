extends SceneTree
## Promo clip capture for the TikTok channel (not a test): a scripted scene in
## the real game, rendered offscreen in portrait 1080x1920 by a second camera
## that mirrors the game camera, saved frame by frame. Run it with a fixed
## frame rate so game time advances exactly one frame per saved image.
## Usage: Godot --path game --fixed-fps 60 --script res://tests/capture_promo_clip.gd -- <clip> [seed=1] [minute=900] [stride=1] [material=stone] [spot=x,z]
## `spot` skips the search (the column the player stands on, printed by an earlier run).
## Clips: terraform (a lasso plateau, stairs up to it and a pond that floods
## from the lake, rewound by undo so the end meets the start: a seamless loop).
## Writes artifacts/promo/<clip>/f_00000.png ... and events.json (frame of each
## beat, for the captions); ffmpeg / Remotion take over from there.

const SIZE := Vector2i(1080,1920)
## The game window keeps the same 9:16 frustum at half size (fits any screen).
const WINDOW := Vector2i(540,960)
## Ortho height (m): Rifthollow's 192 px frame (3.4 m) lands on exactly 2x texels at 1920 px.
const ZOOM := 17.0
## The frame moves this far (m, screen up / right) so the player stands low
## and the action sits mid-frame, clear of the TikTok side buttons.
const FRAME_LIFT := 2.0
const FRAME_SHIFT := -0.6
## Frame rate the capture runs at. It only labels events.json: pass the
## same value to --fixed-fps, or Remotion mis-times every beat.
const FPS := 60
## A loaded machine (other captures, builds) misses the world's 10 s start
## deadline; the capture holds the deadline off and waits this long instead.
const START_WAIT_MSEC := 180000
const SETTLE_FRAMES := 240
const EDIT_WAIT_FRAMES := 600
## Hops toward the spot so streaming keeps the ground resident (as capture_terrain_spots).
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
## Spot search around the spawn (columns) and how many spots are tried for props.
const SEARCH_COLUMNS := 400
const SEARCH_STEP := 2
const SPOT_TRIES := 12
## Terraform layout in columns relative to the player (camera: -x is screen
## up-left, -z screen up-right): plateau, stairs up to its near edge, and a
## pond whose far edges touch the lake.
const PLATEAU := Rect2i(-10,-5,6,5)
const PLATEAU_STEPS := 4
const STAIRS_ROWS := [-3,-2]
const STAIRS_FROM := -1
const STAIRS_TO := -4
const POND := Rect2i(-8,-13,6,6)
const POND_MIN_WATER := 3
const POND_EXTRA_STEPS := 2
## A flat spot: every used column within this many steps of the player's.
const FLAT_STEPS := 1
const STAND := Rect2i(-2,-2,5,5)
## The player stands on a meadow (sand spots read as a desert).
const MEADOWS := ["grass","grove","forest"]
## Choreography (frames at 60 fps).
const IDLE_FRAMES := 24
const GLIDE_FRAMES := 22
const LASSO_FRAMES := 66
const STAIRS_FRAMES := 40
const HOLD_FRAMES := 40
const FLOOD_HOLD_FRAMES := 80
const UNDO_GAP_FRAMES := 12
const END_FRAMES := 20

var app: Node
var tool: RiftTool
var aim := ScriptedAim.new()
var sub: SubViewport
var eye: Camera3D
var directory := ""
var clip := "terraform"
var seed_text := "1"
var minute := 900
var stride := 1
var material := "stone"
var fixed_spot: Variant = null
var recording := false
var frame := 0
## Beats of the clip: [{name, frame}] (frame = saved-frame index).
var events: Array[Dictionary] = []

## The rift tool's pointer, driven by the script instead of the mouse.
class ScriptedAim extends RiftToolAim:
	var point := Vector3.ZERO

	func update() -> void:
		var camera: Camera3D = tool.app.camera
		var screen := camera.unproject_position(point)
		var from := camera.project_ray_origin(screen)
		var along := camera.project_ray_normal(screen)
		if tool.using and tool.terrain_mode():
			var hit: Variant = Plane(Vector3.UP,float(tool.base_level)*TerrainEdits.STEP_METRES).intersects_ray(from,along)
			if hit!=null:
				_aim_plane(hit)
				return
		_aim_hit(_ray(from,along*200.0,PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES))

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var positional := 0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("seed="): seed_text = argument.trim_prefix("seed=")
		elif argument.begins_with("minute="): minute = int(argument.trim_prefix("minute="))
		elif argument.begins_with("stride="): stride = maxi(1,int(argument.trim_prefix("stride=")))
		elif argument.begins_with("material="): material = argument.trim_prefix("material=")
		elif argument.begins_with("spot="):
			var xz := argument.trim_prefix("spot=").split(",")
			fixed_spot = Vector2i(int(xz[0]),int(xz[1]))
		elif not argument.begins_with("--") and positional==0:
			clip = argument
			positional += 1
	if not has_method("_clip_"+clip):
		push_error("Unknown clip "+clip)
		quit(1)
		return
	root.size = WINDOW
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/promo/"+clip)
	DirAccess.make_dir_recursive_absolute(directory)
	for file: String in DirAccess.get_files_at(directory):
		if file.ends_with(".png"): DirAccess.remove_absolute(directory+"/"+file)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = WorldDescriptor.seed_from_input(seed_text)
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC:
		app.world_root.started_usec = Time.get_ticks_usec()
		await process_frame
	if not app.world_ready or app.world_root.status=="FAILED_FALLBACK":
		push_error("World did not start: "+str(app.world_root.failure))
		quit(1)
		return
	print("World ready after %d ms" % (Time.get_ticks_msec()-waiting))
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = minute
	app.player.controls_enabled = false
	# The script owns the tool: no stray mouse or key input reaches the game.
	for node: Node in [app,app.tool]:
		node.set_process_input(false)
		node.set_process_unhandled_input(false)
	tool = app.tool
	aim.tool = tool
	tool.aimer = aim
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	# A calm stage: no creatures wander in (a slime off frame hit the player).
	if app.mobs!=null:
		app.mobs.process_mode = Node.PROCESS_MODE_DISABLED
		app.mobs.visible = false
	_make_eye()
	var ok := false
	match clip:
		"terraform": ok = await _clip_terraform()
	if not ok:
		push_error("Promo clip %s failed; no events.json written" % clip)
		quit(1)
		return
	var file := FileAccess.open(directory+"/events.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"clip":clip,"fps":FPS,"frames":frame,"stride":stride,"events":events},"\t"))
	file.close()
	print("Promo clip %s: %d frames in %s" % [clip,frame,directory])
	quit(0)

## The portrait camera: same world, same frustum, full resolution.
func _make_eye() -> void:
	sub = SubViewport.new()
	sub.size = SIZE
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.msaa_3d = root.msaa_3d
	sub.screen_space_aa = root.screen_space_aa
	sub.use_debanding = root.use_debanding
	sub.canvas_item_default_texture_filter = root.canvas_item_default_texture_filter
	root.add_child(sub)
	eye = Camera3D.new()
	sub.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	RenderingServer.frame_post_draw.connect(_save)

func _mirror() -> void:
	var camera: Camera3D = app.camera
	eye.projection = camera.projection
	eye.size = camera.size
	eye.keep_aspect = camera.keep_aspect
	eye.near = camera.near
	eye.far = camera.far
	eye.cull_mask = camera.cull_mask
	eye.environment = camera.environment
	eye.attributes = camera.attributes
	var basis := camera.global_transform.basis
	eye.global_transform = camera.global_transform.translated(basis.y*FRAME_LIFT+basis.x*FRAME_SHIFT)

func _mark(name: String) -> void:
	events.append({"name":name,"frame":frame})

func _save() -> void:
	if not recording: return
	if frame%stride==0:
		sub.get_texture().get_image().save_png("%s/f_%05d.png" % [directory,frame])
	frame += 1

# --- Clips -------------------------------------------------------------------

func _clip_terraform() -> bool:
	var memory: MatterMemory = app.session.world.player_matter("local")
	memory.credit({material:100000})
	memory.learn_shape("stairs")
	var spot: Variant = await _find_terraform_spot()
	if spot==null:
		push_error("No terraform spot near the spawn")
		return false
	var player: Vector2i = spot
	print("Terraform spot ",player)
	var authority: TerrainEditAuthority = app.world_root.authority
	var ground := authority.height(player)
	var lake := ground
	for cell: Vector2i in _pond_shore(player):
		var surface := authority.water(cell)
		if surface!=TerrainEdits.NO_WATER: lake = mini(lake,surface)
	var pond_steps := maxi(PLATEAU_STEPS,ground-lake+POND_EXTRA_STEPS)
	tool.material = material
	var plateau := _loop(player+PLATEAU.position,PLATEAU.size)
	var stairs: Array[Vector2i] = []
	for i in range(STAIRS_ROWS.size()):
		var row: Array[Vector2i] = []
		for x in range(STAIRS_FROM,STAIRS_TO-1,-1): row.append(player+Vector2i(x,STAIRS_ROWS[i]))
		if i%2==1: row.reverse()
		stairs.append_array(row)
	var pond := _loop(player+POND.position,POND.size)
	var start := _centre(plateau[0])
	aim.point = start
	for i in range(SETTLE_FRAMES): await process_frame
	recording = true
	for i in range(IDLE_FRAMES): await process_frame
	_mark("plateau")
	await _stroke("plateau",0,"free",PLATEAU_STEPS,plateau,LASSO_FRAMES,true)
	await _hold(HOLD_FRAMES)
	_mark("stairs")
	await _stroke("stairs",0,"stairs",PLATEAU_STEPS,stairs,STAIRS_FRAMES,false)
	await _hold(HOLD_FRAMES)
	_mark("pond")
	await _stroke("pond",1,"free",pond_steps,pond,LASSO_FRAMES,true)
	await _hold(FLOOD_HOLD_FRAMES)
	# Rewind: the newest step first, then glide home so the end meets frame 0.
	_mark("undo")
	for i in range(3):
		_mark("undo_%d" % (i+1))
		tool.step_back(true)
		if tool.message!=DuskrootLocale.t("TOOL_UNDONE"): print("Undo %d rejected: %s" % [i+1,tool.message])
		await _hold(UNDO_GAP_FRAMES)
	await _glide(start,GLIDE_FRAMES)
	await _settle()
	_mark("home")
	for i in range(END_FRAMES): await process_frame
	recording = false
	return true

## Nearest flat spot with the lake beyond the pond, free of props once streamed in.
func _find_terraform_spot() -> Variant:
	var authority: TerrainEditAuthority = app.world_root.authority
	var found: Array[Vector2i] = []
	if fixed_spot!=null: found.append(fixed_spot)
	else:
		var started := Time.get_ticks_msec()
		# The generator's 2 m cells rule out most candidates cheaply: the
		# lake must lie beyond the pond's far corner.
		var field := TerracedWorldGenerator.Field.new(app.world_root.runtime.generator)
		var per_cell := roundi(TerrainPresenter.CELL_METRES/TerrainEdits.COLUMN_METRES)
		var spawn := TerrainEdits.column_at(app.player.position.x,app.player.position.z)
		for ring in range(0,SEARCH_COLUMNS,SEARCH_STEP):
			for dy in range(-ring,ring+1,SEARCH_STEP):
				for dx in range(-ring,ring+1,SEARCH_STEP):
					if maxi(absi(dx),absi(dy))!=ring: continue
					var at := spawn+Vector2i(dx,dy)
					var corner := at+POND.position-Vector2i(2,2)
					if not field.is_water(floori(float(corner.x)/per_cell),floori(float(corner.y)/per_cell)): continue
					if not MEADOWS.has(field.biome(floori(float(at.x)/per_cell),floori(float(at.y)/per_cell))): continue
					if _fits(authority,at): found.append(at)
			if found.size()>=SPOT_TRIES: break
		print("Terraform spots: %d (%d ms)" % [found.size(),Time.get_ticks_msec()-started])
	for at: Vector2i in found:
		await _go(Vector3((at.x+0.5)*TerrainEdits.COLUMN_METRES,authority.height(at)*TerrainEdits.STEP_METRES,(at.y+0.5)*TerrainEdits.COLUMN_METRES))
		for i in range(SETTLE_FRAMES): await process_frame
		var blocked := 0
		for cell: Vector2i in _used_columns(at):
			if authority.blocked.call(cell): blocked += 1
		print("Spot ",at," blocked columns: ",blocked)
		if blocked==0: return at
	return null

func _fits(authority: TerrainEditAuthority, at: Vector2i) -> bool:
	var water := 0
	for cell: Vector2i in _pond_shore(at):
		if authority.water(cell)!=TerrainEdits.NO_WATER: water += 1
	if water<POND_MIN_WATER: return false
	var ground := authority.height(at)
	for cell: Vector2i in _used_columns(at):
		if authority.water(cell)!=TerrainEdits.NO_WATER or absi(authority.height(cell)-ground)>FLAT_STEPS: return false
	return true

## Columns beyond the pond's far (screen-up) edges.
func _pond_shore(at: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(POND.size.x): cells.append(at+POND.position+Vector2i(x,-1))
	for y in range(POND.size.y): cells.append(at+POND.position+Vector2i(-1,y))
	return cells

func _used_columns(at: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for rect: Rect2i in [PLATEAU,POND,STAND]:
		for y in range(rect.size.y):
			for x in range(rect.size.x): cells.append(at+rect.position+Vector2i(x,y))
	for row: int in STAIRS_ROWS:
		for x in range(STAIRS_TO,STAIRS_FROM+1): cells.append(at+Vector2i(x,row))
	return cells

# --- Tool choreography ---------------------------------------------------------

## Glides to the stroke's start, holds the use button and draws the cells at
## an eased pace (a closed loop returns to its start), then releases (the
## "<beat>_draw" / "<beat>_hit" events: drawing starts / the terrain changes
## on the next frames).
func _stroke(beat: String, mode: int, template: String, steps: int, cells: Array[Vector2i], frames: int, closed: bool) -> void:
	tool.set_mode(mode)
	tool.set_template(RiftTool.TEMPLATES.find(template))
	tool.steps = clampi(steps,RiftTool.MIN_STEPS,RiftTool.MAX_STEPS)
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	vitals.rift_energy = vitals.rift_energy_max
	await _glide(_centre(cells[0]),GLIDE_FRAMES)
	_mark(beat+"_draw")
	tool._begin()
	var points: Array[Vector3] = []
	for cell: Vector2i in cells: points.append(_centre(cell))
	if closed: points.append(points[0])
	for i in range(frames):
		aim.point = _along(points,ease(float(i+1)/frames,-1.6))
		await process_frame
	await process_frame
	_mark(beat+"_hit")
	tool._end()
	if not tool.last_result.get("ok",false): print("Stroke ",template," rejected: ",tool.last_result)
	await _settle()

func _glide(to: Vector3, frames: int) -> void:
	var from := aim.point
	for i in range(frames):
		aim.point = from.lerp(to,ease(float(i+1)/frames,-2.0))
		await process_frame

func _hold(frames: int) -> void:
	for i in range(frames): await process_frame

func _settle() -> void:
	for i in range(EDIT_WAIT_FRAMES):
		await process_frame
		if app.world_root.edits_settled(): return

## The point at `t` (0..1) along a polyline, by length.
func _along(points: Array[Vector3], t: float) -> Vector3:
	var total := 0.0
	for i in range(1,points.size()): total += points[i-1].distance_to(points[i])
	var left := t*total
	for i in range(1,points.size()):
		var piece := points[i-1].distance_to(points[i])
		if left<=piece and piece>0.0: return points[i-1].lerp(points[i],left/piece)
		left -= piece
	return points[-1]

func _centre(cell: Vector2i) -> Vector3:
	var authority: TerrainEditAuthority = app.world_root.authority
	return Vector3((cell.x+0.5)*TerrainEdits.COLUMN_METRES,authority.height(cell)*TerrainEdits.STEP_METRES,(cell.y+0.5)*TerrainEdits.COLUMN_METRES)

## A closed rectangle loop of `size` columns starting at `start` (as capture_a2_review).
func _loop(start: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(size.x): cells.append(start+Vector2i(x,0))
	for y in range(1,size.y): cells.append(start+Vector2i(size.x-1,y))
	for x in range(size.x-2,-1,-1): cells.append(start+Vector2i(x,size.y-1))
	for y in range(size.y-2,0,-1): cells.append(start+Vector2i(0,y))
	return cells

func _go(target: Vector3) -> void:
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.2:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),HOP_METRES)
		next.y = maxf(target.y,app.player.position.y)+HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(HOP_FRAMES): await physics_frame
