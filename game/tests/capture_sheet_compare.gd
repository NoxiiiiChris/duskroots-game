extends "res://tests/capture_prop_stage.gd"
## The picture of a creature's sheets against the picture of its single
## frames (performance package 6s; a tool for the art gate, not a test): the
## Slime of every element in several clips, poses and facings on the prop
## stage (the game's camera, sun and atmosphere), drawn in one process with
## the clocks stopped, first from the sheets, then from the single frames,
## then from the sheets again, by day and by night. The candidates are read
## from their sheets on trial (CreatureSheets.trial), released or not, and a
## pass that shows another backend than its own fails. The third pass shows what
## two passes of the same kind differ by; with the clocks stopped that should
## be nothing, and what the frames then differ by is the sheets' own.
##
## Layouts: "mixed" (the three size classes, at the largest fitting integer
## scale of the props and at the game's zoom) and "texel" (every slime at
## size 1 with one sprite texel a screen pixel).
## Every pass first builds each form's library on the main thread, as a
## slime's first dress does without the loader, and prints what each took,
## the textures it is drawn from and the texture memory before and after.
## The art gate of the sheets: every shot identical in all three passes
## (2026-10-16, once both kinds are drawn on the frame's canvas and read
## through one texel reader). The probes that found the cause of the earlier
## differences (cropped quads: the shadow twin and nearest-sampling ties) are
## in the history of feature/sheets-6s (tests/sheet_probe.gd, 34e1cbe63).
## Usage: Godot --path game --script res://tests/capture_sheet_compare.gd
## Writes artifacts/sheet-compare/<layout>_<framing>_<light>_<pass>.png and a
## difference picture where two passes differ, and prints the counts. Exits 1
## when any shot differs between its passes (a gate, creature look package 1).
## Windowed, on a machine nobody uses meanwhile.

## [clip, pose, facing] shown for every element.
const POSES := [["idle",0,"south"],["hop",3,"east"],["attack",5,"south-west"],["death",5,"north"],["spawn",2,"north-east"],["sleep",2,"west"]]
const SIZE_CLASSES: Array[float] = [0.74,1.0,1.45]
const PASSES := [["sheets",true],["frames",false],["sheets_again",true]]
## The grid: an element a column, a pose a row (m on the ground and on screen).
const CELL_M := 1.6
## A colour step (of 255) above which a differing pixel is counted as strong.
const STRONG_STEP := 40
## Frames between dropping a pass's libraries and reading the texture memory.
const FREE_FRAMES := 2
const MEGABYTE := 1048576.0

var slimes: Array[SlimeMotion] = []
## Shots whose passes differ.
var differing: Array[String] = []

func run() -> void:
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	stage = Node3D.new()
	stage.name = "PropStage"
	app.add_child(stage)
	_add_player(0)
	(players[0].node as Node3D).position = -right*CELL_M
	directory = ProjectSettings.globalize_path("res://../artifacts/sheet-compare")
	DirAccess.make_dir_recursive_absolute(directory)
	var game_size: float = app.camera.size
	var default_enabled := CreatureSheets.enabled
	# The candidate is read from its sheets whether released or not (its gate).
	var candidates: Array[String] = [SlimeMotion.DATA_ROOT]
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		if not candidates.has(SlimeForm.root(SlimeMotion.DATA_ROOT,element)): candidates.append(SlimeForm.root(SlimeMotion.DATA_ROOT,element))
	for candidate: String in candidates: CreatureSheets.trial[candidate] = true
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	for layout: String in ["mixed","texel"]:
		var framings := {"fit":0.0,"game":game_size} if layout=="mixed" else {"texel":VIEWPORT.y*SlimeMotion.PIXEL_SIZE}
		var shots := {}
		for index in range(PASSES.size()):
			var pass_name: String = PASSES[index][0]
			CreatureSheets.enabled = bool(PASSES[index][1])
			Creature._libraries.clear()
			for i in range(FREE_FRAMES): await process_frame
			var textures_before := _texture_megabytes()
			# Read at once: a library nobody owns may be released at any sweep
			# (CreatureLibraries.GRACE_S).
			var built := _build_forms()
			print("SHEET COMPARE %s, pass %s: the forms' libraries built on the main thread: %s; texture memory %.1f -> %.1f MB" % [
				layout,pass_name,built,textures_before,_texture_megabytes()])
			_slime_grid(layout=="mixed")
			if floor_node==null: _add_floor()
			var cells := 0
			for slime: SlimeMotion in slimes:
				if slime.visual.sprite_frames.get_frame_texture(slime.visual.animation,slime.visual.frame) is SheetFrame: cells += 1
			print("SHEET COMPARE %s, pass %s: %d slimes, %d show a cell of a sheet" % [layout,pass_name,slimes.size(),cells])
			# A pass that does not show what it compares fails (three passes of
			# frames would match each other).
			if slimes.is_empty() or cells!=(slimes.size() if bool(PASSES[index][1]) else 0): differing.append("%s_%s shows the wrong backend" % [layout,pass_name])
			for framing: String in framings:
				forced_size = float(framings[framing])
				clipped = false
				var px_per_m := _frame_camera()
				for night: float in [DAY,NIGHT]:
					_atmosphere(night)
					for slime: SlimeMotion in slimes:
						slime.render_pose()
						slime.form._look_in = 0.0
						slime.form.look(slime,1.0)
					var key := "%s_%s_%s" % [layout,framing,"night" if night>0.5 else "day"]
					var image := await _frame_image()
					image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
					if not shots.has(key): shots[key] = {}
					shots[key][pass_name] = image
					if index==0: print("SHEET COMPARE %s: %.2f screen pixels a sprite texel at size 1%s" % [key,px_per_m*SlimeMotion.PIXEL_SIZE," (clipped)" if clipped else ""])
			for slime: SlimeMotion in slimes: slime.queue_free()
			slimes.clear()
			for i in range(4): await process_frame
		for key: String in shots: _compare(key,shots[key])
	CreatureSheets.enabled = default_enabled
	for candidate: String in candidates: CreatureSheets.trial.erase(candidate)
	Creature._libraries.clear()
	Engine.time_scale = 1.0
	print("SHEET_COMPARE %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

static func _texture_megabytes() -> float:
	return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MEGABYTE

## Builds the plain library and every form's (Creature.library_of, on the
## main thread): "<folder> <ms> ms, <n> textures" each.
func _build_forms() -> String:
	# The plain one first: a form's folder is read from its data.
	var rows: PackedStringArray = [_build_timed(SlimeMotion.DATA_ROOT)]
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var form_root := SlimeForm.root(SlimeMotion.DATA_ROOT,element)
		if not Creature._libraries.has(form_root): rows.append(_build_timed(form_root))
	return ", ".join(rows)

func _build_timed(library_root: String) -> String:
	var began := Time.get_ticks_usec()
	var library: Dictionary = Creature.library_of(library_root)
	var took := (Time.get_ticks_usec()-began)/1000.0
	return "%s %.0f ms, %d textures" % [library_root.trim_suffix("/").get_file(),took,_textures(library.frames)]

## The distinct textures a library's frames are drawn from: a sheet's pages,
## or every single frame.
static func _textures(frames: SpriteFrames) -> int:
	var drawn_from := {}
	for clip: String in frames.get_animation_names():
		for index in range(frames.get_frame_count(clip)):
			var texture := frames.get_frame_texture(clip,index)
			drawn_from[(texture as SheetFrame).page if texture is SheetFrame else texture] = true
	return drawn_from.size()

## The slimes of a pass on the grid; `items` names them for the camera.
func _slime_grid(size_classes: bool) -> void:
	items.clear()
	var elements: Array = [""]+Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS
	var pitch := CELL_M/sin_e
	for element_index in range(elements.size()):
		for pose_index in range(POSES.size()):
			var pose: Array = POSES[pose_index]
			var slime := SlimeMotion.new()
			stage.add_child(slime)
			slime.set_physics_process(false)
			slime.set_body_scale(SIZE_CLASSES[(element_index+pose_index) % SIZE_CLASSES.size()] if size_classes else 1.0)
			slime.set_element(str(elements[element_index]))
			slime.facing = str(pose[2])
			slime.state = str(pose[0])
			var times: Array = slime.data.timing_ms[slime.state]
			var before := 0.0
			for i in range(int(pose[1])): before += float(times[i])
			slime.time_ms = before+1.0
			slime.height_px = float(slime.data.height_px[slime.state][int(pose[1])])
			slime.position = -toward*pitch*pose_index+right*CELL_M*element_index
			slime.render_pose()
			slimes.append(slime)
			items.append({"name":"slime","kind":"slime","node":slime,"shadow":slime.contact_shadow,"model_m":-1.0,
				"width_m":CELL_M,"screen_m":CELL_M,"below_m":0.0,"true_m":1.0,"elevation":0.0})

## What the three passes of one shot differ by.
func _compare(key: String, passes: Dictionary) -> void:
	var sheets: Image = passes["sheets"]
	var frames: Image = passes["frames"]
	var again: Image = passes["sheets_again"]
	if sheets.get_data()==frames.get_data() and sheets.get_data()==again.get_data():
		print("SHEET COMPARE %s: the three passes are identical" % key)
		return
	differing.append(key)
	var unlike := 0
	var noise := 0
	var own := 0
	var strong := 0
	var marks := Image.create_empty(sheets.get_width(),sheets.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(sheets.get_height()):
		for x in range(sheets.get_width()):
			var a := sheets.get_pixel(x,y)
			var b := frames.get_pixel(x,y)
			var c := again.get_pixel(x,y)
			marks.set_pixel(x,y,Color(a.r*0.3,a.g*0.3,a.b*0.3,1.0))
			if a!=c: noise += 1
			if a==b: continue
			unlike += 1
			if a!=c: continue
			own += 1
			var step := maxf(maxf(absf(a.r-b.r),absf(a.g-b.g)),absf(a.b-b.b))*255.0
			if step>STRONG_STEP: strong += 1
			marks.set_pixel(x,y,Color(1,0,1,1) if step>STRONG_STEP else Color(0,1,1,1))
	marks.save_png("%s/%s_difference.png" % [directory,key])
	print("SHEET COMPARE %s: sheets against frames %d pixels of %d, sheets against sheets again %d; the sheets' own (both sheet passes agree, the frames differ) %d, of them over a step of %d: %d" % [
		key,unlike,sheets.get_width()*sheets.get_height(),noise,own,STRONG_STEP,strong])
