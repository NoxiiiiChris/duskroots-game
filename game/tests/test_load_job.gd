extends SceneTree
## Loading (A4.95), headless.
## Scripted job (LoadJob alone):
##   * progress follows the phase weights and never moves backwards;
##   * phases finish in order and only at their counters, a finished later
##     phase never ends the load early;
##   * failure and cancel end the job for good.
## The app's own load of a catalogue world (LocalLoadJob on a real world):
##   * progress rises monotonically and every phase ends at its counter:
##     terrain with the world's verified collision, spawn with its verified
##     ground, surroundings with nothing pending in the visible ring, warm-up
##     after the finished world was drawn REVEAL_FRAMES times;
##   * play never starts before all four phases are done, nor before the
##     shader warm-up and the threaded preload have finished;
##   * every creature of the start area entered the world at its place (its
##     physics body registered there, not swept from the world's origin);
##   * cancel frees the world and the job; readiness of an older request is
##     ignored; the load counts from the confirmation and a world that
##     fails is shown with retry and back. A start has no deadline (user
##     2026-10-09).
## Drawn frames (DrawnFrames, on scripted counters):
##   * only a drawn frame counts; a window that draws nothing counts as idle
##     after the limit, once, and process frames count from then on;
##   * the warm-up waits for that limit once, not once a material, and draws
##     everything again when the window draws again;
##   * its canvas stage lies below the backdrop and draws only while the
##     backdrop covers it, a subject is taken away uncounted when the cover
##     goes (at once, through check_cover), and a change of the 3D scale does
##     not draw it again; every shader file of the game is drawn ahead
##     (spatial or canvas_item), and the engine's own canvas program too; no
##     script or scene uses a canvas feature the stage does not draw
##     (RenderWarmup.CANVAS_UNDRAWN);
##   * the reveal shows the ground's other shaders in its last frames (the
##     twins, or the files' shaders in a world that opens with a cut on),
##     gives them back when the load is cancelled there, begins again when
##     a cut comes on in it, and does not hang in a window that draws nothing.

const SEED := "4821937"
const WAIT_FRAMES := 20000
const WAIT_MSEC := 240000
## Frames the audio server gets to release stopped streams before the exit.
const QUIET_FRAMES := 30
## Physics ticks after the reveal before the creatures' placement is read.
const PLACED_TICKS := 10
## A bare world's reveal, frame by frame: whether the ground holds its twins
## (REVEAL_FRAMES as it is, REVEAL_TWIN_FRAMES with them, then as it was).
const REVEAL_PLAIN: Array[bool] = [false,false,true,true,false]

class ScriptedJob extends LoadJob:
	var feed := {}
	var problem := ""
	func _read(id: String) -> Vector2i:
		return feed.get(id,Vector2i(0,1))
	func _failure() -> String:
		return problem

## The engine's two frame counters, stepped by hand.
class Clock extends RefCounted:
	var process := 0
	var drawn := 0
	func frame(draws: bool) -> void:
		process += 1
		if draws: drawn += 1
	func read_process() -> int:
		return process
	func read_drawn() -> int:
		return drawn
	func frames(draws: bool = true) -> DrawnFrames:
		var counted := DrawnFrames.new()
		counted.process_source = read_process
		counted.drawn_source = read_drawn
		counted.draws = draws
		return counted

var checks := 0
var failures := 0
var app: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	scripted()
	drawn_frames()
	warmup_in_an_idle_window()
	warmup_canvas_covered()
	warmup_reach()
	reveal_forms()
	await real_load()
	print("LOAD TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func drawn_frames() -> void:
	var clock := Clock.new()
	var frames := clock.frames()
	var start := frames.count()
	clock.frame(true)
	clock.frame(true)
	check(frames.count()==start+2 and not frames.idle(),"every drawn frame counts")
	for step in range(DrawnFrames.IDLE_LIMIT-1): clock.frame(false)
	check(frames.count()==start+2 and not frames.idle(),"a process frame without a draw does not count")
	clock.frame(false)
	check(frames.idle() and frames.count()==start+3,"after the limit the window counts as idle and process frames count")
	clock.frame(false)
	check(frames.idle() and frames.count()==start+4,"an idle window counts every process frame")
	clock.frame(true)
	check(not frames.idle() and frames.count()==start+5,"a drawn frame ends the idle state")
	clock.frame(false)
	check(not frames.idle() and frames.count()==start+5,"and the limit is waited for anew")
	var bare := Clock.new()
	var headless := bare.frames(false)
	start = headless.count()
	for step in range(DrawnFrames.IDLE_LIMIT+2): bare.frame(false)
	check(headless.count()==start+DrawnFrames.IDLE_LIMIT+2 and not headless.idle(),"a run without a display counts its process frames and is never idle")

## A warm-up of two plain materials and the engine's own canvas program on
## scripted counters, stepped by hand.
func _stage(clock: Clock) -> RenderWarmup:
	var warm := RenderWarmup.new()
	var list: Array[Dictionary] = []
	for name: String in ["a","b"]: list.append({"name":name,"material":StandardMaterial3D.new(),"instanced":false})
	warm.entries = list
	var canvas: Array[Dictionary] = [{"name":RenderWarmup.DEFAULT_CANVAS,"material":null}]
	warm.canvas_entries = canvas
	warm.frames = clock.frames()
	root.add_child(warm)
	warm.set_process(false)
	return warm

func _step(warm: RenderWarmup, clock: Clock, draws: bool, limit: int) -> int:
	var steps := 0
	while not warm.finished() and steps<limit:
		warm._process(0.0)
		clock.frame(draws)
		steps += 1
	return steps

func warmup_in_an_idle_window() -> void:
	var limit := DrawnFrames.IDLE_LIMIT*8
	var clock := Clock.new()
	var warm := _stage(clock)
	var steps := _step(warm,clock,true,limit)
	check(warm.finished() and steps<DrawnFrames.IDLE_LIMIT,"a window that draws warms every material up without waiting (%d frames)" % steps)
	warm.free()
	clock = Clock.new()
	warm = _stage(clock)
	steps = _step(warm,clock,false,limit)
	check(warm.finished() and steps>=DrawnFrames.IDLE_LIMIT and steps<DrawnFrames.IDLE_LIMIT*2,"a window that draws nothing is waited for once, not once a material (%d frames)" % steps)
	warm._process(0.0)
	check(warm.finished(),"and holds no load while it draws nothing")
	clock.frame(true)
	warm._process(0.0)
	check(not warm.finished() and warm.drawn==0 and warm.canvas_drawn==0,"when it draws again, what was never drawn is drawn now")
	clock.frame(true)
	steps = _step(warm,clock,true,limit)
	check(warm.finished() and steps<DrawnFrames.IDLE_LIMIT,"and that finishes on drawn frames (%d)" % steps)
	clock.frame(true)
	warm._process(0.0)
	check(warm.finished(),"what was drawn is not drawn a third time")
	warm.free()

## The canvas stage (2026-10-14): it draws only while the backdrop covers it,
## below the backdrop's layer; a subject is taken away, uncounted, when the
## cover goes; a change of the 3D picture's scale does not draw it again.
func warmup_canvas_covered() -> void:
	var limit := DrawnFrames.IDLE_LIMIT
	var clock := Clock.new()
	var warm := _stage(clock)
	var cover := [false]
	warm.covered = func() -> bool: return cover[0]
	check(warm._canvas_layer.layer<SpaceBackdrop.LAYER,"the canvas stage lies below the backdrop")
	var steps := _step(warm,clock,true,limit/4)
	check(warm.drawn==warm.entries.size() and warm.canvas_drawn==0 and warm._canvas_subject==null and not warm.finished(),
		"uncovered, nothing is drawn on the canvas and the load waits for it")
	cover[0] = true
	steps = _step(warm,clock,true,limit)
	check(warm.finished() and warm.canvas_drawn==warm.canvas_entries.size() and steps<limit,"covered, it draws on drawn frames (%d)" % steps)
	warm.free()
	clock = Clock.new()
	warm = _stage(clock)
	cover[0] = true
	warm.covered = func() -> bool: return cover[0]
	warm._process(0.0)
	var shown := warm._canvas_subject!=null
	cover[0] = false
	warm._process(0.0)
	clock.frame(true)
	warm._process(0.0)
	check(shown and warm._canvas_subject==null and warm.canvas_drawn==0,"a subject shown when the cover goes is taken away and not counted")
	# The app hands the backdrop's visibility_changed to check_cover: the subject leaves at once.
	cover[0] = true
	warm._process(0.0)
	var waiting := warm._canvas_subject
	cover[0] = false
	warm.check_cover()
	check(waiting!=null and warm._canvas_subject==null and not waiting.visible,"a subject leaves the moment the cover goes, before the next process step")
	cover[0] = true
	_step(warm,clock,true,limit)
	var counted := warm.canvas_drawn
	root.scaling_3d_scale = RenderWarmup.SCALED_STAGE
	warm._process(0.0)
	check(warm.drawn==0 and warm.canvas_drawn==counted,"a change of the 3D scale draws the world's materials again, not the canvas")
	root.scaling_3d_scale = 1.0
	warm.free()

## Every shader file of the game is drawn ahead: a spatial one in the hidden
## stage, a canvas_item one on the UI's canvas; and the engine's own canvas
## program too (a shader elsewhere would compile at its first draw in play).
func warmup_reach() -> void:
	var spatial: Array = RenderWarmup.collect().map(func(entry: Dictionary) -> String: return entry.name)
	var canvas: Array = RenderWarmup.collect_canvas().map(func(entry: Dictionary) -> String: return entry.name)
	var missing := PackedStringArray()
	var files := _shader_files("res://")
	for path: String in files:
		var shader := load(path) as Shader
		var drawn := spatial if shader!=null and shader.get_mode()==Shader.MODE_SPATIAL else canvas if shader!=null and shader.get_mode()==Shader.MODE_CANVAS_ITEM else []
		if not drawn.has(path): missing.append(path)
	check(not files.is_empty() and missing.is_empty(),"every shader file of the game is drawn ahead (%d files; not: %s)" % [files.size(),", ".join(missing)])
	check(canvas.has(RenderWarmup.DEFAULT_CANVAS),"the engine's own canvas program is drawn ahead")
	# A canvas feature that takes a program the stage does not draw (clip_children, a CanvasGroup, 2D lights, particles, meshes).
	var undrawn := PackedStringArray()
	var sources := _files("res://",["gd","tscn"])
	# The warm-up names them itself.
	var warmup_script: Script = RenderWarmup
	sources.erase(warmup_script.resource_path)
	for path: String in sources:
		var text := FileAccess.get_file_as_string(path)
		for feature: String in RenderWarmup.CANVAS_UNDRAWN:
			if text.contains(feature): undrawn.append("%s in %s" % [feature,path])
	check(not sources.is_empty() and undrawn.is_empty(),"no script or scene uses a canvas feature the warm-up does not draw (%d files; %s): draw it in RenderWarmup.CanvasSubject first" % [sources.size(),", ".join(undrawn)])

## Every shader file below `folder`, the addons left out.
static func _shader_files(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension()==RenderWarmup.SHADER_EXTENSION: found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		if folder.path_join(sub)!="res://addons": found.append_array(_shader_files(folder.path_join(sub)))
	return found

## Every file with one of `extensions` below `folder`, the addons and the
## tests left out (the game's own scripts and scenes).
static func _files(folder: String, extensions: Array[String]) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in extensions: found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		var path := folder.path_join(sub)
		if path!="res://addons" and path!="res://tests" and not sub.begins_with("."): found.append_array(_files(path,extensions))
	return found

## The ground's shader on `material` in each frame of a bare world's reveal:
## true where it is the twin. `cancel_at` cancels the load after that poll;
## a cut comes on after the poll `cut_at`.
func _reveal(clock: Clock, material: ShaderMaterial, twin: Shader, draws: bool, cancel_at: int = -1, cut_at: int = -1) -> Array[bool]:
	var world := WorldRoot.new()
	var job := LocalLoadJob.create(world,1,false)
	job.frames = clock.frames()
	var forms: Array[bool] = []
	while job.running() and forms.size()<DrawnFrames.IDLE_LIMIT*2:
		job.poll()
		if forms.size()==cancel_at: job.cancel()
		if forms.size()==cut_at:
			CutawayGlobals.put(CutawayGlobals.CAVE_CUT,0.0)
			CutawayGlobals.settle()
		forms.append(material.shader==twin)
		clock.frame(draws)
	world.free()
	return forms

func reveal_forms() -> void:
	var source := load(TerrainCastShaders.SOURCES[0]) as Shader
	var twin := TerrainCastShaders.twin(source)
	var material := ShaderMaterial.new()
	TerrainCastShaders.give(material,source)
	var plain := REVEAL_PLAIN
	check(_reveal(Clock.new(),material,twin,true)==plain,"the reveal draws the world as it is, then with the ground's twins, and gives the files' shaders back")
	var cancelled := _reveal(Clock.new(),material,twin,true,LocalLoadJob.REVEAL_FRAMES+1)
	check(cancelled.size()==LocalLoadJob.REVEAL_FRAMES+2 and not cancelled[-1] and not TerrainCastShaders.cut,"a load cancelled in the twins' frames gives the files' shaders back")
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,0.0)
	CutawayGlobals.settle()
	var cut: Array[bool] = []
	for form: bool in plain: cut.append(not form)
	check(material.shader==twin and _reveal(Clock.new(),material,twin,true)==cut,"a world that opens with a cut on draws the files' shaders in the reveal's last frames")
	check(material.shader==twin and TerrainCastShaders.cut,"and keeps the twins the cut asks for")
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayGlobals.settle()
	# A cut that comes on in the twins' frames: the reveal begins again and draws both forms.
	var late := _reveal(Clock.new(),material,twin,true,-1,LocalLoadJob.REVEAL_FRAMES)
	var again: Array[bool] = [false,false,false]
	again.append_array(cut)
	check(late==again,"a cut that comes on in the reveal starts it again: the twins and then the files' shaders are drawn (%s)" % str(late))
	check(material.shader==twin and TerrainCastShaders.cut,"and the ground keeps what that cut asks for")
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayGlobals.settle()
	var hidden := _reveal(Clock.new(),material,twin,false)
	check(hidden.size()>=DrawnFrames.IDLE_LIMIT and hidden.size()<DrawnFrames.IDLE_LIMIT+plain.size()+2 and not hidden[-1],"a window that draws nothing does not hold the reveal (%d frames)" % hidden.size())
	check(material.shader==source and not TerrainCastShaders.cut and not CutawayGlobals.active,"the ground is left with its files' shaders")

func scripted() -> void:
	var weights := 0.0
	for id: String in LoadJob.PHASES: weights += float(LoadJob.WEIGHTS[id])
	check(is_equal_approx(weights,1.0) and LoadJob.WEIGHTS.size()==LoadJob.PHASES.size(),"the phase weights cover the ring")
	var job := ScriptedJob.new(7,123)
	var finished := [0]
	var ended: Array[String] = []
	job.finished.connect(func() -> void: finished[0] += 1)
	job.phase_finished.connect(func(id: String) -> void: ended.append(id))
	check(job.running() and job.progress()==0.0 and job.phase()==LoadJob.TERRAIN,"a fresh job runs at zero in the terrain phase")
	check(job.belongs_to(7) and not job.belongs_to(8) and job.confirmed_usec==123,"a job knows its request and its confirmation")
	job.feed[LoadJob.TERRAIN] = Vector2i(5,25)
	job.poll()
	check(is_equal_approx(job.progress(),0.55*5.0/25.0),"progress follows the terrain counter by its weight")
	job.feed[LoadJob.TERRAIN] = Vector2i(3,25)
	job.poll()
	check(is_equal_approx(job.progress(),0.55*5.0/25.0) and job.counters(LoadJob.TERRAIN)==Vector2i(3,25),"a counter that falls never moves the progress back")
	# Later phases already complete: the load still waits for the terrain.
	for id: String in [LoadJob.SPAWN,LoadJob.SURROUNDINGS,LoadJob.WARMUP]: job.feed[id] = Vector2i(1,1)
	job.feed[LoadJob.TERRAIN] = Vector2i(24,25)
	job.poll()
	check(job.running() and job.phase()==LoadJob.TERRAIN and job.progress()<0.55 and ended.is_empty(),"finished later phases never end the load early")
	check(job.counters(LoadJob.WARMUP)==Vector2i(0,1),"a phase not reached yet shows no progress")
	job.feed[LoadJob.TERRAIN] = Vector2i(25,25)
	job.poll()
	check(job.done() and job.progress()==1.0 and job.phase()=="" and finished[0]==1,"the job is done when every phase reached its counter")
	check(ended==LoadJob.PHASES,"the phases finished in order")
	job.poll()
	check(finished[0]==1,"a finished job reports once")
	# Phase by phase, with empty and overfull counters.
	var steps := ScriptedJob.new()
	steps.feed[LoadJob.TERRAIN] = Vector2i(0,0)
	steps.poll()
	check(steps.phase()==LoadJob.TERRAIN and steps.progress()==0.0,"an empty counter is not a finished phase")
	steps.feed[LoadJob.TERRAIN] = Vector2i(40,25)
	steps.poll()
	check(steps.phase()==LoadJob.SPAWN and is_equal_approx(steps.progress(),0.55),"an overfull counter is clamped and ends the phase")
	steps.feed[LoadJob.SPAWN] = Vector2i(1,1)
	steps.feed[LoadJob.SURROUNDINGS] = Vector2i(16,64)
	steps.poll()
	check(steps.phase()==LoadJob.SURROUNDINGS and is_equal_approx(steps.progress(),0.65+0.2*0.25),"the surroundings phase shows its share")
	steps.feed[LoadJob.SURROUNDINGS] = Vector2i(64,64)
	steps.feed[LoadJob.WARMUP] = Vector2i(1,2)
	steps.poll()
	check(steps.phase()==LoadJob.WARMUP and steps.running() and is_equal_approx(steps.progress(),0.85+0.15*0.5),"the warm-up phase is the last one")
	# Failure and cancel.
	var broken := ScriptedJob.new()
	var reasons: Array[String] = []
	broken.failed.connect(func(message: String) -> void: reasons.append(message))
	broken.feed[LoadJob.TERRAIN] = Vector2i(10,25)
	broken.poll()
	broken.problem = "no ground"
	broken.poll()
	check(broken.state==LoadJob.State.FAILED and broken.error=="no ground" and reasons==["no ground"],"a failure ends the job with its reason")
	broken.problem = ""
	for id: String in LoadJob.PHASES: broken.feed[id] = Vector2i(1,1)
	broken.poll()
	broken.cancel()
	check(broken.state==LoadJob.State.FAILED and not broken.done(),"a failed job stays failed")
	var cancelled := ScriptedJob.new()
	cancelled.cancel()
	for id: String in LoadJob.PHASES: cancelled.feed[id] = Vector2i(1,1)
	cancelled.poll()
	check(cancelled.state==LoadJob.State.CANCELLED and not cancelled.done() and cancelled.progress()==0.0,"a cancelled job never finishes")

func real_load() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	var created: Dictionary = app.catalogue.create("Load Test %d" % Time.get_ticks_msec(),SEED)
	check(created.ok,"the test world is created")
	var descriptor: WorldDescriptor = created.descriptor
	var before := Time.get_ticks_usec()
	check(app.open_world(descriptor,"flame"),"the world opens")
	var job: LoadJob = app.load_job
	check(job!=null and job.running() and job.belongs_to(app.load_epoch) and job.confirmed_usec>=before,"a load request creates its job at the confirmation")
	var world: GeneratedWorld = app.world_root
	check(world.started_usec>=job.confirmed_usec,"the load counts from the confirmation")
	check(world.behind_loading_screen,"the world loads behind the loading screen")
	# The loading screen reads the job alone.
	var screen: LoadingScreen = app.world_menu.loading_screen
	check(screen!=null and screen.job==job and app.world_menu.preview.get_parent()==screen.orbit,"the loading screen shows the world's planet in the orbit")
	check(is_equal_approx(screen.orbit.speed,LoadingScreen.ORBIT_SPEED) and (screen.orbit.state().borders as PackedFloat32Array).size()==LoadJob.PHASES.size()-1,"the glint circles and the ring marks the phase borders")
	var ring_follows := true
	var last := 0.0
	var monotonic := true
	var early_play := false
	var phase_rules := true
	# Read inside the job's own signals, so at the very poll that decided.
	var seen := {"pending":-1,"ring_frame":-1,"done_frame":-1}
	job.phase_finished.connect(func(id: String) -> void:
		if id!=LoadJob.SURROUNDINGS: return
		seen.pending = world.start_area_pending(LocalLoadJob.VISIBLE_RING_METRES)
		seen.ring_frame = Engine.get_process_frames())
	job.finished.connect(func() -> void: seen.done_frame = Engine.get_process_frames())
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.load_job!=job or Time.get_ticks_msec()-waited>WAIT_MSEC: break
		if job.progress()<last: monotonic = false
		last = job.progress()
		if app.started and not job.done(): early_play = true
		if is_instance_valid(screen) and job.progress()>0.0 and not is_equal_approx(float(screen.orbit.state().progress),job.progress()): ring_follows = false
		if job.done() and not (app.warmup.finished() and app.shared_preload.finished()): early_play = true
		# A phase is finished only when the world's own state says so.
		if job.phase_done(LoadJob.TERRAIN) and world.status=="LOADING": phase_rules = false
		if job.phase_done(LoadJob.SPAWN) and world.status!="READY": phase_rules = false
		if app.world_ready: break
	check(job.done() and app.world_ready,"the load finishes (state %d, phase '%s', world %s)" % [job.state,job.phase(),world.status])
	check(monotonic and is_equal_approx(job.progress(),1.0),"the progress rises monotonically to one")
	check(ring_follows,"the ring shows the job's progress")
	check(app.world_menu.loading_screen==null and app.menu_items.find_child("LoadingScreen",true,false)==null,"the loading screen is gone after the reveal")
	check(phase_rules,"terrain and spawn end at the world's real state")
	check(seen.pending==0,"the surroundings end with nothing pending in the visible ring (%d)" % seen.pending)
	check(not early_play and app.started and app.app_state=="playing","play starts only after all four phases")
	check(seen.ring_frame>=0 and seen.done_frame-seen.ring_frame>=LocalLoadJob.REVEAL_FRAMES+LocalLoadJob.REVEAL_TWIN_FRAMES,"the finished world is drawn before the reveal, also with the ground's twins (%d frames)" % (seen.done_frame-seen.ring_frame))
	check(not TerrainCastShaders.cut and not CutawayGlobals.active,"after the reveal the ground holds its files' shaders again")
	check(not world.behind_loading_screen and world.status=="READY","the revealed world runs on its play budget")
	check(job.counters(LoadJob.TERRAIN).y==25,"the terrain phase counts the 25 chunks of the start area")
	# Every creature of the start area entered the world at its place: added
	# first and placed after, its physics body swept its shapes from the world's
	# origin for a step (ActorContact.PLACEMENT_SLACK_M, 2026-10-14).
	for step in range(PLACED_TICKS): await physics_frame
	var creatures := app.get_tree().get_nodes_in_group(ActorContact.GROUP).size()
	check(creatures>0 and ActorContact.placed_late.is_empty(),"every creature's body entered the world at its place (%d creatures; placed after: %s)" % [creatures,", ".join(ActorContact.placed_late)])
	# Every library a chunk of the start asked for when it became resident was
	# owned by the ring ahead before (KindsAhead, 2026-10-15).
	check(KindsAhead.unplanned.is_empty(),"the start area's kinds were asked for ahead of its residency (unplanned: %s)" % ", ".join(KindsAhead.unplanned))
	# The warm sources ran from the title and are part of the last phase.
	var shaders: Array = app.warmup.entries.map(func(entry: Dictionary) -> String: return entry.name)
	check(app.warmup.finished() and app.warmup.counters().y>=20,"the render warm-up drew every world material (%d)" % app.warmup.counters().y)
	check("res://scripts/world/terrain_top.gdshader" in shaders and "res://art/shaders/character/dr_character_sprite.gdshader" in shaders,"terrain and character shaders are warmed")
	check(shaders.all(func(name: String) -> bool: return not name.contains("/ui/")),"menu shaders are not part of the world warm-up")
	# The catalogue's particle looks are drawn instanced too (GeneratedLooks).
	var instanced: Array = app.warmup.entries.filter(func(entry: Dictionary) -> bool: return entry.instanced).map(func(entry: Dictionary) -> String: return entry.name)
	check(RenderWarmup.INSTANCED.all(func(path: String) -> bool: return path in instanced),"the instanced cover shader is drawn through a MultiMesh")
	check(app.shared_preload.finished() and app.shared_preload.counters().y>2000 and app.shared_preload.failed.is_empty(),"the prop textures were preloaded (%d, %d failed)" % [app.shared_preload.counters().y,app.shared_preload.failed.size()])
	# The start's creature libraries are the third source (MobDirector.counters, 2026-10-16): the reveal waits for them.
	var creature_libraries: int = job.counters(LoadJob.WARMUP).y-(app.warmup.counters().y+app.shared_preload.counters().y+LocalLoadJob.REVEAL_FRAMES+LocalLoadJob.REVEAL_TWIN_FRAMES)
	check(creature_libraries>0 and app.mobs.counters().x==app.mobs.counters().y,"the warm-up phase counts the render warm-up, the preload, the start's creature libraries (%d) and the reveal frames" % creature_libraries)
	# A sound's files were read at its first play, in play: they are preloaded with the textures.
	var sounds := SharedPreload.sounds()
	var catalogue := SfxCatalogue.new()
	var named := 0
	for id: String in catalogue.ids(): named += (catalogue._entries[id].get("files",[]) as Array).size()
	check(sounds.size()==named and named>0 and Array(sounds).all(func(path: String) -> bool: return app.shared_preload.paths.has(path)),"every sound's files are preloaded before a world is revealed (%d of %d)" % [sounds.size(),named])
	# Pause: the mockup's order, the ornament, no book.
	app.show_menu()
	var entries := app.menu_items.find_child("Entries",true,false) as VBoxContainer
	var order: Array = []
	if entries!=null: order = entries.get_children().map(func(node: Node) -> String: return str(node.name))
	check(order==["ContinueButton","SaveButton","ReloadButton","RespawnButton","SettingsButton","ExitToTitle","QuitButton"],"the pause menu lists its entries in order (%s)" % str(order))
	check(app.menu_items.find_children("*","MenuOrnament",true,false).size()==1 and app.menu_items.find_child("PauseTitle",true,false)!=null,"the pause menu carries title and ornament")
	app.resume()
	# Readiness of an older request is ignored.
	app.app_state = "loading"
	app.started = false
	app.world_load.world_ready_reached(app.load_epoch-1)
	check(not app.started and app.app_state=="loading","a stale load epoch never starts play")
	app.app_state = "playing"
	app.started = true
	# Saving writes the stats beside an untouched descriptor.
	var descriptor_path: String = app.catalogue.folder_for(descriptor.world_id)+"/"+WorldCatalogue.DESCRIPTOR_FILE
	var descriptor_bytes := FileAccess.get_file_as_bytes(descriptor_path)
	for frame in range(30): await process_frame
	check(app.session.save_session(),"the open world saves")
	var stats: WorldStats = app.catalogue.stats(descriptor)
	check(stats.known() and stats.play_seconds>0.0 and stats.last_played_unix>0,"a save writes the play statistics")
	check(FileAccess.get_file_as_bytes(descriptor_path)==descriptor_bytes,"the descriptor is byte-identical after playing and saving")
	check(app.close_world(true) and app.load_job==null and app.world_root==null and app.app_state=="title","leaving the world ends its request")
	# Cancel in the middle of a load.
	check(app.open_world(descriptor,""),"the saved world opens again")
	var second: LoadJob = app.load_job
	var epoch: int = app.load_epoch
	for frame in range(4):
		await process_frame
	check(second.running() and not app.started,"the second load is under way")
	app.cancel_load()
	check(second.state==LoadJob.State.CANCELLED and app.load_job==null and app.world_root==null,"cancel ends the job and frees the world")
	check(app.load_epoch>epoch and not app.world_ready and not app.started and app.app_state=="title","cancel returns to the menus")
	for frame in range(4): await process_frame
	second.poll()
	check(not second.done() and not app.started,"a cancelled request never starts play later")
	# A world that fails while loading fails its request visibly.
	check(app.open_world(descriptor,""),"the world opens a third time")
	var third: LoadJob = app.load_job
	(app.world_root as GeneratedWorld).fail("Test failure")
	for frame in range(6):
		await process_frame
		if app.load_job==null: break
	check(third.state==LoadJob.State.FAILED and third.error!="" and app.world_root==null,"a failed world fails the request")
	check(app.load_error!="" and app.world_menu.view=="failed" and not app.started,"the failure is shown with retry and back")
	check(app.catalogue.delete(descriptor.world_id).ok,"the test world is removed")
	# A stream still playing when the process ends is held by the audio
	# server, which the engine reports as an error: stop them and let the
	# server release them before leaving.
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
