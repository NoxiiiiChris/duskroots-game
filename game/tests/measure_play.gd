extends SceneTree
## Play measurement (a tool, not a test; Documentation/plan/performance.md,
## package 7): seed 1 at noon, a walk or a stand read frame by frame in the
## window state a player has (windowed or full screen, a frame cap, vsync, a
## terrain shadow step), with what the performance directive asks of a
## reading: frames a second (mean, 1 % low, minimum), the frame's median,
## p95, p99 and maximum, the share of frames over one and over two 60 Hz
## refreshes, the frame's phases (FramePhases), the world's streaming step
## with its slowest job, memory, and a fixed loop as the yardstick of the
## main thread's own speed. Nothing is reduced while it reads: the rows are
## kept and printed at the end, in windows of WINDOW_SECONDS and as a whole,
## with the slowest frames; `--out=` writes one row a frame (CSV).
## Run with the display awake and the user's session unlocked, never beside
## another Godot, and name the engine binary with every reading;
## tools/perf/play/run_play.sh does it with the machine's state beside it.
## Usage: Godot --path game --script res://tests/measure_play.gd -- [options]
##   --seconds=<n>   the reading's length (120)
##   --seed=<digits> the world's seed (1)
##   --cap=<n>       graphics/fps_cap (0: none)
##   --vsync         graphics/vsync on (off without it)
##   --mode=<m>      graphics/window_mode: windowed, fullscreen, exclusive_fullscreen
##   --size=<w>x<h>  graphics/window_size (1280x800)
##   --screen=<n>    graphics/monitor (without it: the test settings' one)
##   --shadows=<s>   graphics/terrain_shadows: full, efficient, fast
##   --resolution=<s> graphics/render_resolution: high, medium, low (without
##                   it: high, the screen's own pixels)
##   --scale=<f>     the 3D picture's size against the surface's, past the
##                   setting (1: every pixel of the surface, as before
##                   2026-10-13; a whole fraction is scaled up texel by texel)
##   --no-3d         the camera draws no 3D layer and the sun casts no shadow (a
##                   trial: what the scripts, the streaming and the generation
##                   load the machine with; no node is hidden, the simulation
##                   runs as it does)
##   --stand         no walk
##   --minute=<n>    the frozen clock's minute of the day (720: noon; 0:
##                   midnight), for the light set-ups of other hours
##   --start=<x>,<z> the reading begins at this place of the world (m): the body
##                   is put there before the settle frames, and the tool waits
##                   until the ground stands there and the world's jobs are done
##   --cave=<s>[,<s>] the body stands at the nearest rift, steps into its cave at
##                   the first second of the reading and, with a second one, back
##                   out at that (a stand: the passage moves the body); the
##                   passage's states are printed with their seconds, rows and
##                   drawn frames, and when the cave and its creatures' libraries
##                   were ready
##   --menu=<s>[,<s>] the pause menu is opened at the first second of the reading
##                   and, with a second one, closed at that: the first draw of
##                   a screen with its own canvas shader in play (the walk
##                   holds while the game is paused)
##   --first-ticks=<n> the first <n> physics ticks of every creature that arrives
##                   are called by the tool, node by node, and stamped (the node's
##                   own turn in the tree rests meanwhile, so it ticks at the
##                   step's start, before the others): what a creature's first
##                   ticks cost by kind, script and tick, and how much of a
##                   row's physics scripts they are (column first_ticks_ms)
##   --probe-adds=<s> every <s> seconds one of three stimuli in turn, apart from any
##                   creature: 1, an empty node with a physics tick put into the
##                   tree (the engine's physics list grows and is sorted at the next
##                   step); 2, a plain node with no tick (the tree changes, the list
##                   does not); 3, a kept node's physics tick switched off and on
##                   (the list is sorted, the tree does not change). Column probe:
##                   the stimulus in the first row with a physics tick after it
## Every reading has the column pre_ms: from the tool's own physics_frame stamp
## (connected last) to the first node's physics tick (PlayFirst, the lowest
## priority): the engine's picking, the group's queued calls and, when its list
## changed, the list's sort (Codex, read j of 2026-10-14), summed over a row's ticks.
## The app's own developer options pass through (`--spawn-biome=<id>`,
## `--stage=<id>` with `--ancient=<id>`): a start in another biome, or a
## stage whose figure spawns in the settle frames before the reading.
##   --heading=<x>,<z> the walk's direction on the ground (DIRECTION without it):
##                   a player's way through a place it stuttered (its probe)
##   --speed=<m/s>   the slid walk's speed (SPEED: the player's run); a reading
##                   of how far a kind loads ahead (KindsAhead) at a faster
##                   walk, as a status effect makes it
##   --pace=<m>      the walk turns round every <m> metres from its start: the
##                   same ground again and again, no new chunk after the first
##                   leg while <m> stays under half a chunk
##   --input         the player walks by held input with its own physics; without
##                   it the body is slid along a line with its physics held (the
##                   walk of measure_streaming.gd)
##   --profile=<n>   every <n> seconds a window of the engine's own script
##                   profiler is closed and printed (every GDScript function's
##                   total and own time and its calls: tools/perf/play/
##                   profile.py reads them), with the nodes that are processed
##                   by script counted beside it. The engine must be started
##                   with -d (its local debugger owns the profiler). A profiled
##                   run is slower: read shares and growth from it, not the frame
##   --out=<path>    a CSV row per frame
##   --picture=<f>   the reading's last frame as a PNG (the surface as drawn)
##   --sheets=<s>    the creatures' frames: on, from their sprite sheets where an
##                   export has them; off, from their single frames
##                   (CreatureSheets, package 6s; without it the game's default)
## Every creature library's load is timed from its request on, the world's
## start included (LibraryClock), and printed with its textures at the end.
const CaptureStart := preload("res://tests/capture_start.gd")
const FramePhases := preload("res://tests/frame_phases.gd")
const LibraryClock := preload("res://tests/library_clock.gd")

const DEFAULT_SECONDS := "120"
const NOON_MINUTE := 720
## The slide: a run along one line, as in measure_streaming.gd.
const SPEED := 3.9
const DIRECTION := Vector2(1.0,0.6)
const SETTLE_FRAMES := 240
const WINDOW_SECONDS := 15.0
## One 60 Hz refresh and two: a frame over the first missed a refresh.
const REFRESH_MS := 1000.0/60.0
const TWO_REFRESHES_MS := 2000.0/60.0
## The streaming step's own budget (WorldJobs.FRAME_BUDGET_USEC), in ms.
const STEP_BUDGET_MS := WorldJobs.FRAME_BUDGET_USEC/1000.0
## The fixed loop that reads the main thread's own speed, and how often.
const YARDSTICK_ROUNDS := 10000
const YARDSTICK_EVERY := 30
## The slowest frames printed with their parts, and the share behind "1 % low".
const WORST := 10
const LOW_SHARE := 0.01
const LOWEST_SHARE := 0.001
const MEGABYTE := 1048576.0
const KILOBYTE := 1024.0
## The renderer's figures of every frame: the column's name, the monitor and what it is divided by.
const RENDER_MONITORS: Array[Array] = [
	["textures_kb",Performance.RENDER_TEXTURE_MEM_USED,KILOBYTE],
	["buffers_kb",Performance.RENDER_BUFFER_MEM_USED,KILOBYTE],
	["draws",Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME,1.0],
	["drawn_objects",Performance.RENDER_TOTAL_OBJECTS_IN_FRAME,1.0],
	["primitives",Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME,1.0]]
## The input walk: held directions in turn, each for LEG_TICKS physics ticks;
## a leg that makes less than STUCK_METRES in STUCK_TICKS is left early.
const INPUT_LEGS: Array[Array] = [["move_right"],["move_right","move_up"],["move_up"],["move_right","move_down"]]
const HELD_ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","sprint"]
## When every leg in turn was stuck the figure backs off one of these ways
## for DETOUR_TICKS and tries its legs again (the first long reading stood
## against a massif for minutes and generated a third of a walk's chunks).
const DETOURS: Array[Array] = [["move_left","move_up"],["move_left","move_down"]]
const DETOUR_TICKS := 240
const LEG_TICKS := 480
## The engine's script profiler (--profile) and the scripts a census line names.
const PROFILER := &"scripts"
const CENSUS_NAMES := 14
const STUCK_TICKS := 90
const STUCK_METRES := 1.0
## The settings the app starts with here: the test runs' own with the
## reading's window. A full screen moved to another screen after the start
## stayed where it was (c4 of 2026-10-13), so the window opens where it reads.
const TEST_SETTINGS := "user://duskroot_test_runs/settings.cfg"
const START_SETTINGS := "user://duskroot_test_runs/measure_play.cfg"
## --start and --cave: how long the tool waits for the ground at the place
## (s) and how many quiet frames end the wait; how far from its rift the body
## stands (m, toward the camera) and how far away a rift is looked for (m).
const PLACE_WAIT_SECONDS := 90.0
const PLACE_QUIET_FRAMES := 60
const RIFT_STAND_M := 2.0
const RIFT_REACH_M := 700.0
## WorldSpaces' states in their order, and the one in which a cave loads.
const PASSAGE_STATES: Array[String] = ["idle","pulling","closing","loading","returning","opening","throwing"]
const PASSAGE_LOADING := 3
## --probe-adds: the stimuli in turn, how many frames an added node stays, and the empty
## tick's script. PlayFirst's script: the time from the tool's stamp to its own tick.
const PROBE_TICKED := 1
const PROBE_PLAIN := 2
const PROBE_TOGGLED := 3
const PROBE_KINDS := 3
const PROBE_FRAMES := 30
const PROBE_SOURCE := "extends Node\nfunc _physics_process(_delta: float) -> void:\n\tpass\n"
const FIRST_SOURCE := "extends Node\nvar began := 0\nvar spent := 0\nfunc _physics_process(_delta: float) -> void:\n\tif began>0: spent += Time.get_ticks_usec()-began\n\tbegan = 0\n"

var _frame_ms := PackedFloat32Array()
var _at_ms := PackedFloat64Array()
## The frame's phases, _phase_count values a frame in FramePhases.PHASES' order.
var _phase_ms := PackedFloat32Array()
var _phase_count: int = FramePhases.PHASES.size()
var _step_ms := PackedFloat32Array()
var _job_ms := PackedFloat32Array()
var _job_names := PackedStringArray()
var _waiting := PackedInt32Array()
var _residents := PackedInt32Array()
var _creatures := PackedInt32Array()
## The yardstick's reading in the frames that ran it, 0 in the others.
var _yard_ms := PackedFloat32Array()
## Physics ticks of the frame, generation tasks in flight, chunks generated so far.
var _ticks := PackedInt32Array()
var _in_flight := PackedInt32Array()
var _generated := PackedInt32Array()
## What the renderer held and drew in the frame (RENDER_MONITORS in their order), so a long render
## phase can be laid beside an upload or a fuller picture.
var _render := PackedInt32Array()
## The engine's count of drawn frames when the row was taken: the row holds the draw one before it
## (a probe build's line for that draw names this count less one).
var _drawn := PackedInt32Array()
## Too few frames were drawn for a reading (_totals): it ends with a failure.
var _void := false
## The creatures that came into the world since the row before, by their script ("+" between
## them): a creature's first ticks are the scripts' peak, by kind.
var _arrived := PackedStringArray()
var _arriving: PackedStringArray = []
## The world's own part of the physics ticks since the row before (ms): the chunks that became
## resident in them (their props placed, the cover queued, their listeners), and the listeners alone.
var _resident_ms := PackedFloat32Array()
var _listeners_ms := PackedFloat32Array()
## --first-ticks: the arrivals whose first ticks the tool calls ({kind, node, tick, nodes}), every
## stamped call by "<kind>/<script> tick <n>" (ms), and the stamped time since the row before.
var _watched: Array[Dictionary] = []
var _first_ticks := {}
var _stamped_ms := 0.0
var _stamped := PackedFloat32Array()
## pre_ms by row; --probe-adds: the stimulus in a row (0: none) and the one not yet in a row with a tick.
var _pre := PackedFloat32Array()
var _probed := PackedInt32Array()
var _probe_pending := 0
## Chunks asked for and not resident yet: key -> usec they were first seen as
## a generation task (and the ones whose task has ended). The tasks' own times
## on their workers and every finished way from the request to resident
## ground (ms).
var _awaited := {}
var _timed := {}
var _asked := 0
var _task_ms := PackedFloat32Array()
var _wait_ms := PackedFloat32Array()
## The same for the chunks whose mesh came from the chunk cache (ChunkCache.HIT;
## counted in the two above as well).
var _hits := {}
## The runtime whose chunks are followed.
var _followed: ChunkRuntimeCoordinator
var _hit_task_ms := PackedFloat32Array()
var _hit_wait_ms := PackedFloat32Array()
var _leg := -1
var _leg_began := 0
var _checked := 0
var _checked_at := Vector2.ZERO

func _initialize() -> void:
	call_deferred("run")

func _option(name: String, fallback: String) -> String:
	var prefix := "--%s=" % name
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix): return argument.trim_prefix(prefix)
	return fallback

func _flag(name: String) -> bool:
	return OS.get_cmdline_user_args().has("--"+name)

func _yardstick() -> float:
	var began := Time.get_ticks_usec()
	var x := 12345
	for index in range(YARDSTICK_ROUNDS):
		x = (x*1103515245+12345)&0x7fffffff
	return (Time.get_ticks_usec()-began)/1000.0

static func _sorted(values: PackedFloat32Array) -> PackedFloat32Array:
	var copy := values.duplicate()
	copy.sort()
	return copy

## The value at `share` of sorted values (0.5: the median).
static func _at(sorted: PackedFloat32Array, share: float) -> float:
	if sorted.is_empty(): return 0.0
	return sorted[mini(sorted.size()-1,int(sorted.size()*share))]

static func _over(values: PackedFloat32Array, limit: float) -> int:
	var count := 0
	for value: float in values:
		if value>limit: count += 1
	return count

## Frames a second of the slowest `share` of the frames (their mean).
static func _low_fps(sorted: PackedFloat32Array, share: float) -> float:
	if sorted.is_empty(): return 0.0
	var count := maxi(1,int(sorted.size()*share))
	var sum := 0.0
	for index in range(sorted.size()-count,sorted.size()): sum += sorted[index]
	return 1000.0*count/maxf(sum,0.001)

static func _percent(count: int, total: int) -> float:
	return 100.0*count/maxi(1,total)

func _screens() -> String:
	var rows := PackedStringArray()
	for index in range(DisplayServer.get_screen_count()):
		rows.append("[%d] %s at %s, scale %.1f, %.0f Hz" % [index,str(DisplayServer.screen_get_size(index)),str(DisplayServer.screen_get_position(index)),
			DisplayServer.screen_get_scale(index),DisplayServer.screen_get_refresh_rate(index)])
	return "primary %d, largest scale %.1f; %s" % [DisplayServer.get_primary_screen(),DisplayServer.screen_get_max_scale(),"; ".join(rows)]

func _memory() -> Dictionary:
	return {
		"heap":Performance.get_monitor(Performance.MEMORY_STATIC)/MEGABYTE,
		"textures":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MEGABYTE,
		"video":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/MEGABYTE,
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
	}

## Notes when a chunk is first seen as a generation task, its task's own
## time once the task has ended, and when the chunk is resident.
func _follow_chunks(runtime: ChunkRuntimeCoordinator, now: int) -> void:
	# A passage swaps the world: its runtime's keys are another space's.
	if runtime!=_followed:
		_followed = runtime
		_awaited.clear()
		_timed.clear()
		_hits.clear()
	for key: String in runtime.jobs:
		if not _awaited.has(key):
			_awaited[key] = now
			_asked += 1
		if not _timed.has(key) and WorkerThreadPool.is_task_completed(runtime.jobs[key].task):
			_timed[key] = true
			var out: Dictionary = runtime.jobs[key].out
			if out.get(ChunkCache.STATUS)==ChunkCache.HIT: _hits[key] = true
			_task_ms.append(float(out.get("ms",0.0)))
			if _hits.has(key): _hit_task_ms.append(float(out.get("ms",0.0)))
	for key: String in _awaited.keys():
		# Released before it was resident: a later request is followed afresh.
		if not (runtime.jobs.has(key) or runtime.pending.has(key) or runtime.residents.has(key)):
			_awaited.erase(key)
			_timed.erase(key)
			_hits.erase(key)
			continue
		if not runtime.residents.has(key): continue
		_wait_ms.append((now-int(_awaited[key]))/1000.0)
		if _hits.has(key): _hit_wait_ms.append((now-int(_awaited[key]))/1000.0)
		_awaited.erase(key)
		_timed.erase(key)
		_hits.erase(key)

## The nodes whose script is called every physics tick and every frame, by
## script: "<script> <count>" from the most frequent on.
## A node's kind: its script's file name.
## --first-ticks: calls the next physics tick of every watched arrival's nodes and stamps each call.
func _tick_arrivals(count: int) -> void:
	var delta := 1.0/Engine.physics_ticks_per_second
	for entry: Dictionary in _watched.duplicate():
		var body: Node = entry.node
		if not is_instance_valid(body) or not body.is_inside_tree():
			_watched.erase(entry)
			continue
		# Its own turn comes back in the step after its last stamped tick: given back
		# in the same step's physics_frame, the tree's pass would tick it twice (Codex, read j).
		if int(entry.tick)>=count:
			for node: Variant in entry.nodes:
				if is_instance_valid(node): (node as Node).set_physics_process(true)
			_watched.erase(entry)
			continue
		if int(entry.tick)==0:
			# Its own tick and its children's leave the tree's turn while they are stamped.
			var nodes: Array[Node] = [body]
			nodes.append_array(body.find_children("*","",true,false))
			for node: Node in nodes:
				if node.has_method("_physics_process") and node.is_physics_processing():
					node.set_physics_process(false)
					entry.nodes.append(node)
		entry.tick = int(entry.tick)+1
		for node: Variant in entry.nodes:
			if not is_instance_valid(node): continue
			var began := Time.get_ticks_usec()
			(node as Node).call("_physics_process",delta)
			var ms := (Time.get_ticks_usec()-began)/1000.0
			_stamped_ms += ms
			var stamp_key := "%s/%s tick %d" % [str(entry.kind),_kind(node as Node) if is_instance_valid(node) else "gone",int(entry.tick)]
			# A plain Array: a packed one taken out of the dictionary is a copy.
			if not _first_ticks.has(stamp_key): _first_ticks[stamp_key] = []
			(_first_ticks[stamp_key] as Array).append(ms)

## The rift nearest to the player within RIFT_REACH_M ({} without one).
func _nearest_rift(app: Node) -> Dictionary:
	var generator: TerracedWorldGenerator = (app.world_root as GeneratedWorld).runtime.generator
	var from := Vector2(app.player.global_position.x,app.player.global_position.z)
	var nearest := {}
	for site: Dictionary in generator.rift_sites().within(generator,from,RIFT_REACH_M):
		if nearest.is_empty() or from.distance_to(site.centre)<from.distance_to(nearest.centre): nearest = site
	return nearest

## Puts the body at `place` on the ground there and waits until that ground
## stands and the world's jobs are done; false when it did not within
## PLACE_WAIT_SECONDS.
func _stand_at(app: Node, place: Vector3) -> bool:
	var world: GeneratedWorld = app.world_root
	var player: CharacterBody3D = app.player
	player.stillness.hold_physics(PlayerStillness.SCRIPTED)
	var began := Time.get_ticks_msec()
	var quiet := 0
	while quiet<PLACE_QUIET_FRAMES:
		if Time.get_ticks_msec()-began>PLACE_WAIT_SECONDS*1000.0: return false
		var hit := world.terrain_ray(place.x,place.z)
		player.global_position = Vector3(place.x,float(hit.position.y) if not hit.is_empty() else player.global_position.y,place.z)
		quiet = quiet+1 if not hit.is_empty() and world.jobs_idle() and world.runtime.jobs.is_empty() else 0
		await process_frame
	player.safe_spawn = player.global_position
	player.fall_watch.forget()
	app.last_safe_position = player.global_position
	if _flag("input"): player.stillness.release_physics(PlayerStillness.SCRIPTED)
	print("PLAY place: the body stands at %s after %.1f s" % [str(player.global_position),(Time.get_ticks_msec()-began)/1000.0])
	return true

static func _kind(node: Node) -> String:
	var script := node.get_script() as Script
	return node.get_class() if script==null else script.resource_path.get_file().get_basename()

## A node with a script made from `source` (the tool's own probes).
static func _runtime_node(source: String, title: String) -> Node:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	var node := Node.new()
	node.name = title
	node.set_script(script)
	return node

func _census() -> String:
	var physics := {}
	var process := {}
	var engine_physics := {}
	var engine_process := {}
	var listed := 0
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		# The internal children too: the engine's list holds them (Codex, read j).
		pending.append_array(node.get_children(true))
		if node.is_physics_processing() or node.is_physics_processing_internal(): listed += 1
		if node.is_physics_processing_internal(): engine_physics[node.get_class()] = int(engine_physics.get(node.get_class(),0))+1
		if node.is_processing_internal(): engine_process[node.get_class()] = int(engine_process.get(node.get_class(),0))+1
		var script := node.get_script() as Script
		if script==null: continue
		var name := script.resource_path.get_file()
		if node.is_physics_processing(): physics[name] = int(physics.get(name,0))+1
		if node.is_processing(): process[name] = int(process.get(name,0))+1
	return "every tick: %s; every frame: %s; the engine's physics list %d nodes, of them ticked by the engine itself: %s; its own every frame: %s" % [_counted(physics),_counted(process),listed,_counted(engine_physics),_counted(engine_process)]

func _counted(counts: Dictionary) -> String:
	var names: Array = counts.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return int(counts[a])>int(counts[b]))
	var total := 0
	for name: String in names: total += int(counts[name])
	var rows := PackedStringArray()
	for name: String in names.slice(0,CENSUS_NAMES): rows.append("%s %d" % [name,counts[name]])
	return "%d nodes (%s)" % [total,", ".join(rows)]

## Holds the next leg's directions when the leg is over or makes no way.
## The ticks the leg held now lasts, the legs in a row that were stuck and
## the detours taken.
var _leg_ticks := LEG_TICKS
var _stuck_legs := 0
var _detours := 0

func _steer(player: CharacterBody3D) -> void:
	var tick := Engine.get_physics_frames()
	var here := Vector2(player.global_position.x,player.global_position.z)
	var stuck := false
	if tick-_checked>=STUCK_TICKS:
		stuck = here.distance_to(_checked_at)<STUCK_METRES
		_checked = tick
		_checked_at = here
	if _leg>=0 and not stuck and tick-_leg_began<_leg_ticks: return
	for action: String in HELD_ACTIONS: Input.action_release(action)
	_stuck_legs = _stuck_legs+1 if stuck else 0
	var held: Array = []
	if _stuck_legs>=INPUT_LEGS.size():
		held = DETOURS[_detours%DETOURS.size()]
		_detours += 1
		_stuck_legs = 0
		_leg_ticks = DETOUR_TICKS
	else:
		_leg = (_leg+1)%INPUT_LEGS.size()
		held = INPUT_LEGS[_leg]
		_leg_ticks = LEG_TICKS
	_leg_began = tick
	for action: String in held: Input.action_press(action)
	Input.action_press("sprint")

func run() -> void:
	var seconds := float(_option("seconds",DEFAULT_SECONDS))
	var cap := int(_option("cap","0"))
	var vsync := _flag("vsync")
	var cave_at := _option("cave","").split_floats(",",false)
	var first_ticks := int(_option("first-ticks","0"))
	var probe_every := float(_option("probe-adds","0"))
	var stand := _flag("stand") or not cave_at.is_empty()
	var by_input := _flag("input")
	var sheets := _option("sheets","")
	if not sheets in ["","on","off"]:
		print("PLAY: --sheets is on or off"); quit(1); return
	# Before any creature library is built.
	if not sheets.is_empty(): CreatureSheets.enabled = sheets=="on"
	var app: Node = load("res://scenes/main.tscn").instantiate()
	# The window as the game's own settings apply it, from the app's first
	# frame; the cap and the sync follow after the start, so every reading
	# loads its world alike.
	var values: Dictionary = SettingsStore.new(TEST_SETTINGS).load_values()
	values["graphics/window_mode"] = _option("mode","windowed")
	values["graphics/window_size"] = _option("size","1280x800")
	values["graphics/monitor"] = int(_option("screen",str(values["graphics/monitor"])))
	values["graphics/vsync"] = false
	values["graphics/fps_cap"] = 0
	values[TerrainShadowMesh.SETTING] = _option("shadows",TerrainShadowMesh.FULL)
	values[RenderResolution.SETTING] = _option("resolution",RenderResolution.HIGH)
	if SettingsStore.new(START_SETTINGS).save_values(values)!=OK:
		print("PLAY: an option is no valid setting"); quit(1); return
	app.settings_path = START_SETTINGS
	root.add_child(app)
	var clock := LibraryClock.new()
	clock.app = app
	root.add_child(clock)
	await process_frame
	if app.quality_adapter.apply(values)!=OK or app.display_adapter.apply(values)!=OK:
		print("PLAY: an option is no valid setting"); quit(1); return
	# The 3D picture's size is the game's own (RenderResolution) unless a scale is given.
	if not _option("scale","").is_empty(): root.scaling_3d_scale = float(_option("scale","1"))
	var drawn := not _flag("no-3d")
	# A covered window stops drawing; a full screen has its own space.
	if root.mode==Window.MODE_WINDOWED: DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app.developer_seed = _option("seed","1")
	app.open_world(null)
	# The world start's length: each load phase as it finishes, from the request (the warm-up's end is
	# the reveal).
	var load_from := Time.get_ticks_usec()
	var load_phases: Array[String] = []
	app.load_job.phase_finished.connect(func(id: String) -> void: load_phases.append("%s %.2f s" % [id,(Time.get_ticks_usec()-load_from)/1000000.0]))
	if not await CaptureStart.wait_ready(self,app):
		print("PLAY: world fell back"); quit(1); return
	print("PLAY load: %s; ready %.2f s after the request" % [", ".join(load_phases),(Time.get_ticks_usec()-load_from)/1000000.0])
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = int(_option("minute",str(NOON_MINUTE)))
	# Where the reading starts: a named place, or the nearest rift for a passage.
	var rift := {}
	var place: Variant = null
	if not cave_at.is_empty():
		rift = _nearest_rift(app)
		if rift.is_empty():
			print("PLAY: no rift within %.0f m" % RIFT_REACH_M); quit(1); return
		place = (rift.origin as Vector3)+CardinalFacing.screen_to_world(Vector2(0.0,RIFT_STAND_M))
	elif not _option("start","").is_empty():
		var parts := _option("start","").split_floats(",",false)
		place = Vector3(parts[0],0.0,parts[1])
	if place!=null:
		var stands: bool = await _stand_at(app,place)
		if not stands:
			print("PLAY: no ground at %s" % str(place)); quit(1); return
	# The frames before the reading: a stage's figure spawns in them.
	var settle_longest := 0.0
	var settle_at := 0
	var settle_last := Time.get_ticks_usec()
	for frame in range(SETTLE_FRAMES):
		await process_frame
		var settle_now := Time.get_ticks_usec()
		if settle_now-settle_last>settle_longest*1000.0:
			settle_longest = (settle_now-settle_last)/1000.0
			settle_at = frame
		settle_last = settle_now
	print("PLAY settle: the longest of its %d frames %.1f ms (frame %d), minute %d; creature libraries built on the main thread before the reading: with no request before %s, after a request %s" % [
		SETTLE_FRAMES,settle_longest,settle_at,int(app.session.world.state.minute),str(CreatureFrameLoader.unannounced),str(CreatureFrameLoader.late)])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = cap
	if not drawn:
		app.camera.cull_mask = 0
		app.sun.shadow_enabled = false
	var version := Engine.get_version_info()
	print("PLAY engine: %s (%s), %s, %s; %s; %s" % [version["string"],str(version["hash"]).left(9),"editor build" if OS.has_feature("editor") else "export template",
		"debug" if OS.is_debug_build() else "release",RenderingServer.get_video_adapter_name(),OS.get_executable_path()])
	print("PLAY screens: "+_screens())
	print("PLAY creature frames: from %s" % CreatureSheets.summary())
	# The picture's own pixels (a headless run has none).
	var picture := root.get_texture().get_image()
	print("PLAY window: mode %d on screen %d, size %s, picture %s, 3D scale %.2f, vsync mode %d, cap %d, terrain shadows %s" % [root.mode,root.current_screen,str(root.size),
		str(picture.get_size()) if picture!=null else "none",root.scaling_3d_scale,DisplayServer.window_get_vsync_mode(),Engine.max_fps,TerrainShadowMesh.mode])
	var walk := "stand" if stand else "walk"
	print("PLAY run: %s%s, %s, %.0f s from %s, yardstick %.3f ms" % [walk,"" if drawn else " (the 3D world not drawn)","the player's own physics and input" if by_input else "the body slid, its physics held",seconds,Time.get_time_string_from_system(),_yardstick()])
	# The kinds the world start waited for (KindsAhead), then the reading's own from here.
	print("PLAY kinds ahead%s at the start: %s" % ["" if KindsAhead.enabled else " (OFF)",KindsAhead.report()])
	KindsAhead.forget_notes()
	var world: GeneratedWorld = app.world_root
	var player: CharacterBody3D = app.player
	if not by_input: player.stillness.hold_physics(PlayerStillness.SCRIPTED)
	var heading := _option("heading","").split_floats(",",false)
	var direction := (Vector2(heading[0],heading[1]) if heading.size()==2 else DIRECTION).normalized()
	var pace := float(_option("pace","0"))
	var speed := float(_option("speed",str(SPEED)))
	var paced := 0.0
	var last_tick := Engine.get_physics_frames()
	var at := Vector2(player.global_position.x,player.global_position.z)
	var set_out := at
	var phases: Node = FramePhases.new()
	root.add_child(phases)
	var first := _runtime_node(FIRST_SOURCE,"PlayFirst")
	first.process_physics_priority = -FramePhases.LAST
	first.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(first)
	var probe_kept: Node = null
	var probe_script: Script = null
	if probe_every>0.0:
		probe_kept = _runtime_node(PROBE_SOURCE,"PlayProbeKept")
		root.add_child(probe_kept)
		probe_script = probe_kept.get_script()
	var probe_node: Node = null
	var probe_left := 0
	var probe_next := probe_every
	var probe_kind := 0
	var memory_before := _memory()
	var chunks_before := world.terrain.size()
	var yard_pending := 0.0
	var profile_every := float(_option("profile","0"))
	var profiled := profile_every>0.0 and EngineDebugger.has_profiler(PROFILER)
	if profile_every>0.0 and not profiled: print("PLAY: no script profiler (start the engine with -d)")
	var profile_frames := 0
	var profile_ticks := 0
	await process_frame
	phases.frame()
	if profiled or probe_every>0.0 or first_ticks>0: print("PLAY census at the start: "+_census())
	if profiled:
		EngineDebugger.profiler_enable(PROFILER,true)
	var began := Time.get_ticks_usec()
	var last := began
	var profile_from := began
	# When the ground took its twins (a cut, a view or the raster came on) and gave them back.
	var cut := TerrainCastShaders.cut
	var cuts: PackedStringArray = ["on at the start" if cut else "off at the start"]
	# A creature library a class builds on the main thread from here on is in the reading.
	CreatureFrameLoader.unannounced.clear()
	CreatureFrameLoader.late.clear()
	ActorContact.placed_late.clear()
	# The first creature of each kind that comes into the world in the reading, by its script.
	var kinds := {}
	for node: Node in app.mobs.get_children(): kinds[_kind(node)] = "there at the start"
	for node: Node in app.mobs.fragments.get_children(): kinds[_kind(node)] = "there at the start"
	var first_seen := func(node: Node) -> void:
		var kind := _kind(node)
		_arriving.append(kind)
		if first_ticks>0: _watched.append({"kind":kind,"node":node,"tick":0,"nodes":[]})
		if not kinds.has(kind): kinds[kind] = "at %.1f s (row %d)" % [(Time.get_ticks_usec()-began)/1000000.0,_frame_ms.size()]
	# The fragment mobs and what they fling or leave come in below the director's
	# FragmentSpawner (before 2026-10-14 the tool did not see them arrive).
	var watch_arrivals := func(director: Node) -> void:
		for parent: Node in [director,director.get("fragments")]:
			if parent!=null and not parent.child_entered_tree.is_connected(first_seen): parent.child_entered_tree.connect(first_seen)
	watch_arrivals.call(app.mobs)
	# A passage (--cave): what was asked, WorldSpaces' states and when the cave and its creatures were ready.
	var passage: PackedStringArray = []
	var passage_state := 0
	var asked := 0
	var cave_ready := false
	var cave_loaded := false
	var stamp := func(what: String) -> String:
		return "%s at %.2f s (row %d, drawn frame %d)" % [what,(Time.get_ticks_usec()-began)/1000000.0,_frame_ms.size()-1,Engine.get_frames_drawn()]
	# The pause menu (--menu): when it was opened and closed.
	var menu_at := _option("menu","").split_floats(",",false)
	if first_ticks>0: physics_frame.connect(_tick_arrivals.bind(first_ticks))
	# Connected last: what follows it in a step until PlayFirst ticks is the engine's own.
	physics_frame.connect(func() -> void: first.set("began",Time.get_ticks_usec()))
	var menus: PackedStringArray = []
	while last-began<seconds*1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		# A passage swaps the app's world and its creatures' director.
		world = app.world_root
		if app.mobs!=null: watch_arrivals.call(app.mobs)
		var dt := (now-last)/1000000.0
		var phase: Dictionary = phases.frame()
		_frame_ms.append(dt*1000.0)
		_at_ms.append((now-began)/1000.0)
		for name: String in FramePhases.PHASES:
			# The yardstick ran in the process step of the frame before.
			_phase_ms.append(float(phase[name])-(yard_pending if name==FramePhases.PROCESS_SCRIPTS else 0.0))
		_step_ms.append(world.last_step_ms)
		_job_names.append(str(world.last_step_job[0]))
		_job_ms.append(float(world.last_step_job[1]))
		_waiting.append(world.jobs.waiting.size())
		_residents.append(world.runtime.residents.size())
		_creatures.append(app.mobs.get_child_count())
		_arrived.append("+".join(_arriving))
		_arriving.clear()
		_resident_ms.append(world.resident_ms)
		_listeners_ms.append(world.resident_listeners_ms)
		world.resident_ms = 0.0
		world.resident_listeners_ms = 0.0
		_stamped.append(_stamped_ms)
		_stamped_ms = 0.0
		var tick := Engine.get_physics_frames()
		_ticks.append(tick-last_tick)
		_pre.append(int(first.get("spent"))/1000.0)
		first.set("spent",0)
		_probed.append(_probe_pending if tick>last_tick else 0)
		if tick>last_tick: _probe_pending = 0
		if probe_every>0.0:
			if probe_node!=null:
				probe_left -= 1
				if probe_left<=0:
					probe_node.queue_free()
					probe_node = null
			if probe_node==null and (now-began)/1000000.0>=probe_next:
				probe_next += probe_every
				probe_kind = probe_kind%PROBE_KINDS+1
				if probe_kind==PROBE_TOGGLED:
					probe_kept.set_physics_process(false)
					probe_kept.set_physics_process(true)
				else:
					probe_node = Node.new()
					probe_node.name = "PlayProbe"
					if probe_kind==PROBE_TICKED: probe_node.set_script(probe_script)
					root.add_child(probe_node)
					probe_left = PROBE_FRAMES
				_probe_pending = probe_kind
		profile_frames += 1
		profile_ticks += tick-last_tick
		last_tick = tick
		_in_flight.append(world.runtime.jobs.size())
		_generated.append(world.runtime.generated)
		for monitor: Array in RENDER_MONITORS: _render.append(int(Performance.get_monitor(monitor[1])/float(monitor[2])))
		_drawn.append(Engine.get_frames_drawn())
		if TerrainCastShaders.cut!=cut:
			cut = not cut
			cuts.append("%s at %.1f s (row %d, drawn frame %d)" % ["on" if cut else "off",(now-began)/1000000.0,_frame_ms.size()-1,Engine.get_frames_drawn()])
		_follow_chunks(world.runtime,now)
		if menus.size()<menu_at.size() and now-began>=menu_at[menus.size()]*1000000.0:
			if menus.is_empty(): app.show_menu()
			else: app.resume()
			menus.append(stamp.call("opened" if menus.is_empty() else "closed"))
		if not cave_at.is_empty():
			var spaces: Node = app.spaces
			if asked==0 and now-began>=cave_at[0]*1000000.0:
				asked = 1
				passage.append(stamp.call("the way in %s" % ("asked" if spaces.enter(rift) else "REFUSED")))
			elif asked==1 and cave_at.size()>1 and now-began>=cave_at[1]*1000000.0:
				asked = 2
				passage.append(stamp.call("the way out %s" % ("asked" if spaces.leave() else "REFUSED")))
			var state := int(spaces.get("_state"))
			if state!=passage_state:
				# No frame saw the cave ready before the arrival: the libraries held nothing back.
				if passage_state==PASSAGE_LOADING and not cave_ready: passage.append("the cave ready in the frame of its arrival")
				passage_state = state
				cave_ready = false
				cave_loaded = false
				passage.append(stamp.call(PASSAGE_STATES[state]))
			if state==PASSAGE_LOADING:
				if not cave_ready and world.status=="READY":
					cave_ready = true
					passage.append(stamp.call("the cave ready"))
				if not cave_loaded and app.mobs!=null and app.mobs.creatures_loaded():
					cave_loaded = true
					passage.append(stamp.call("its creatures' libraries loaded"))
		if by_input:
			if not stand: _steer(player)
		elif cave_at.is_empty():
			# The walk holds while the game is paused (--menu): moved on meanwhile, the body would
			# land far ahead at the resume and every chunk and creature behind it would leave in
			# one frame (c13: 32 chunks, 21 creatures, a frame of 61 ms that no player can make).
			var step := (0.0 if stand or paused else speed)*dt
			if pace>0.0:
				paced += step
				if paced>=pace:
					paced = -pace
					direction = -direction
			at += direction*step
			var hit := world.terrain_ray(at.x,at.y)
			player.global_position = Vector3(at.x,hit.position.y if not hit.is_empty() else player.global_position.y,at.y)
		var vitals: PlayerVitalsState = app.session.world.player_vitals(app.session.actor_id)
		vitals.health = vitals.health_max
		if profiled and now-profile_from>=profile_every*1000000.0:
			# Closing the profiler prints its window; opening it again clears it.
			print("PLAY profile to %.2f s over %d frames and %d ticks" % [(now-began)/1000000.0,profile_frames,profile_ticks])
			EngineDebugger.profiler_enable(PROFILER,false)
			EngineDebugger.profiler_enable(PROFILER,true)
			print("PLAY census to %.0f s: %s" % [(now-began)/1000000.0,_census()])
			profile_frames = 0
			profile_ticks = 0
			# The printing is not the game's: the next frame begins after it.
			now = Time.get_ticks_usec()
			profile_from = now
		yard_pending = 0.0
		if _frame_ms.size()%YARDSTICK_EVERY==0:
			yard_pending = _yardstick()
			# The yardstick is not the game's: the next frame begins after it.
			now = Time.get_ticks_usec()
		_yard_ms.append(yard_pending)
		last = now
	for action: String in HELD_ACTIONS: Input.action_release(action)
	if profiled: EngineDebugger.profiler_enable(PROFILER,false)
	var here := Vector2(player.global_position.x,player.global_position.z)
	var window_from := 0
	var window_began := 0.0
	for index in range(_frame_ms.size()):
		if _at_ms[index]-window_began>=WINDOW_SECONDS*1000.0 or index==_frame_ms.size()-1:
			print("PLAY window to %.0f s: %s" % [_at_ms[index]/1000.0,_line(window_from,index+1)])
			window_from = index+1
			window_began = _at_ms[index]
	print("PLAY total: "+_line(0,_frame_ms.size()))
	print("PLAY cutaway (the ground's twins): "+", ".join(cuts))
	if probe_every>0.0 or first_ticks>0: print("PLAY census at the end: "+_census())
	if not cave_at.is_empty():
		print("PLAY cave: the rift %s (tier %s, %s), the body %.1f m from it; %s" % [str(rift.id),str(rift.tier),str(rift.get("element","")),RIFT_STAND_M,", ".join(passage)])
	if not menus.is_empty(): print("PLAY menu: "+", ".join(menus))
	print("PLAY chunks becoming resident: the longest placing of a chunk's props %.1f ms, its parts %s" % [world.place_peak_ms,str(world.place_peak_parts)])
	if first_ticks>0:
		var stamps: Array = _first_ticks.keys()
		stamps.sort()
		for stamp_key: String in stamps:
			var taken := _sorted(PackedFloat32Array(_first_ticks[stamp_key]))
			if taken.is_empty(): continue
			print("PLAY first ticks: %s: n %d, median %.2f ms, max %.2f ms" % [stamp_key,taken.size(),taken[taken.size()/2],taken[taken.size()-1]])
	if by_input: print("PLAY input walk: %d detours round what stopped every leg" % _detours)
	var firsts: PackedStringArray = []
	for kind: String in kinds: firsts.append("%s %s" % [kind,kinds[kind]])
	print("PLAY first creature of a kind: "+", ".join(firsts))
	print("PLAY creature libraries built on the main thread in the reading: with no request before %s, after a request %s" % [
		str(CreatureFrameLoader.unannounced),str(CreatureFrameLoader.late)])
	print("PLAY creature bodies placed or moved after they entered the tree without ActorContact.enter or reset: %s" % str(ActorContact.placed_late))
	print("PLAY creature libraries released (CreatureLibraries): %s; failed to load: %s" % [str(CreatureLibraries.released),str(CreatureFrameLoader.failed_roots)])
	print("PLAY creature library loads, from the request seen to ready: "+clock.report())
	_totals(world)
	var memory_after := _memory()
	print("PLAY memory MB: static %.0f -> %.0f, textures %.0f -> %.0f, video %.0f -> %.0f; objects %d -> %d, nodes %d -> %d; live chunks %d -> %d; %.0f m from the start" % [
		memory_before.heap,memory_after.heap,memory_before.textures,memory_after.textures,memory_before.video,memory_after.video,
		memory_before.objects,memory_after.objects,memory_before.nodes,memory_after.nodes,chunks_before,world.terrain.size(),here.distance_to(set_out)])
	_worst()
	var out := _option("out","")
	if not out.is_empty(): _write_rows(out)
	var shot := _option("picture","")
	if not shot.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shot)
		print("PLAY picture: %s" % shot)
	quit(1 if _void else 0)

func _slice(values: PackedFloat32Array, from: int, to: int) -> PackedFloat32Array:
	return _sorted(values.slice(from,to))

## One phase's value of every frame.
func _phase(name: String) -> PackedFloat32Array:
	var column := FramePhases.PHASES.find(name)
	var values := PackedFloat32Array()
	for index in range(_frame_ms.size()): values.append(_phase_ms[index*_phase_count+column])
	return values

## The frames `from` to `to` in one line.
func _line(from: int, to: int) -> String:
	var frames := _slice(_frame_ms,from,to)
	var count := frames.size()
	var span := (_at_ms[to-1]-(_at_ms[from-1] if from>0 else 0.0))/1000.0 if count>0 else 0.0
	var yards := PackedFloat32Array()
	for index in range(from,to):
		if _yard_ms[index]>0.0: yards.append(_yard_ms[index])
	yards.sort()
	return "n=%d fps=%.1f median=%.2f p95=%.1f p99=%.1f max=%.1f over%.1f=%.2f%% over%.1f=%.2f%% | physics=%.2f process=%.2f render=%.2f idle=%.2f | step max=%.1f over budget=%d | yard=%.3f" % [
		count,count/maxf(span,0.001),_at(frames,0.5),_at(frames,0.95),_at(frames,0.99),_at(frames,1.0),
		REFRESH_MS,_percent(_over(frames,REFRESH_MS),count),TWO_REFRESHES_MS,_percent(_over(frames,TWO_REFRESHES_MS),count),
		_at(_slice(_phase(FramePhases.PHYSICS_SCRIPTS),from,to),0.5),_at(_slice(_phase(FramePhases.PROCESS_SCRIPTS),from,to),0.5),
		_at(_slice(_phase(FramePhases.RENDER),from,to),0.5),_at(_slice(_phase(FramePhases.IDLE),from,to),0.5),
		_at(_slice(_step_ms,from,to),1.0),_over(_step_ms.slice(from,to),STEP_BUDGET_MS),_at(yards,0.5)]

## The whole reading: frame rates, the busy part of the frame, the phases, the jobs.
func _totals(world: GeneratedWorld) -> void:
	print("PLAY kinds ahead%s in the reading: %s" % ["" if KindsAhead.enabled else " (OFF)",KindsAhead.report()])
	var count := _frame_ms.size()
	var frames := _sorted(_frame_ms)
	# A covered window or a locked screen draws nothing and the numbers look good
	# (2026-11-01: 144.9 fps with no frame drawn).
	_void = DisplayServer.get_name()!="headless" and not _flag("no-3d") and _drawn[count-1]-_drawn[0]<count/2
	if _void: print("PLAY CHECK FAILED, the reading is void: %d frames drawn in %d rows (the window now: mode %d, focused %s, can draw %s)" % [_drawn[count-1]-_drawn[0],count,root.mode,str(root.has_focus()),str(DisplayServer.window_can_draw())])
	print("PLAY fps: mean %.1f, 1 %% low %.1f, 0.1 %% low %.1f, minimum %.1f" % [1000.0*count/maxf(_at_ms[count-1],0.001),_low_fps(frames,LOW_SHARE),_low_fps(frames,LOWEST_SHARE),1000.0/maxf(_at(frames,1.0),0.001)])
	print("PLAY frame ms: median %.2f, p95 %.2f, p99 %.2f, p99.9 %.2f, max %.1f; over %.2f ms %d (%.2f %%), over %.2f ms %d (%.2f %%)" % [_at(frames,0.5),_at(frames,0.95),_at(frames,0.99),_at(frames,0.999),_at(frames,1.0),
		REFRESH_MS,_over(frames,REFRESH_MS),_percent(_over(frames,REFRESH_MS),count),TWO_REFRESHES_MS,_over(frames,TWO_REFRESHES_MS),_percent(_over(frames,TWO_REFRESHES_MS),count)])
	# The frame without its idle end (where a frame cap sleeps): what the game needed.
	var busy := PackedFloat32Array()
	var idle := _phase(FramePhases.IDLE)
	for index in range(count): busy.append(_frame_ms[index]-idle[index])
	busy.sort()
	print("PLAY busy ms (the frame without its idle end): median %.2f, p95 %.2f, p99 %.2f, max %.1f; over %.2f ms %d (%.2f %%), over %.2f ms %d (%.2f %%)" % [_at(busy,0.5),_at(busy,0.95),_at(busy,0.99),_at(busy,1.0),
		REFRESH_MS,_over(busy,REFRESH_MS),_percent(_over(busy,REFRESH_MS),count),TWO_REFRESHES_MS,_over(busy,TWO_REFRESHES_MS),_percent(_over(busy,TWO_REFRESHES_MS),count)])
	var rows := PackedStringArray()
	for name: String in FramePhases.PHASES:
		var values := _sorted(_phase(name))
		rows.append("%s %.2f / %.2f / %.1f" % [name,_at(values,0.5),_at(values,0.99),_at(values,1.0)])
	print("PLAY phases ms, median / p99 / max: "+", ".join(rows))
	var steps := _sorted(_step_ms)
	# Each frame names the slowest job of its streaming step.
	var kinds := {}
	for index in range(count):
		if _job_names[index].is_empty(): continue
		var kind: Array = kinds.get(_job_names[index],[0,0.0])
		kinds[_job_names[index]] = [int(kind[0])+1,maxf(float(kind[1]),_job_ms[index])]
	var jobs := PackedStringArray()
	for name: String in kinds: jobs.append("%s in %d frames, slowest %.1f ms" % [name,kinds[name][0],kinds[name][1]])
	print("PLAY world step ms: median %.2f, p99 %.2f, max %.1f; over its %.0f ms budget in %d frames (%.2f %%); slowest job by kind: %s" % [_at(steps,0.5),_at(steps,0.99),_at(steps,1.0),
		STEP_BUDGET_MS,_over(steps,STEP_BUDGET_MS),_percent(_over(steps,STEP_BUDGET_MS),count),", ".join(jobs)])
	var yards := PackedFloat32Array()
	for value: float in _yard_ms:
		if value>0.0: yards.append(value)
	yards.sort()
	print("PLAY yardstick ms: fastest %.3f, median %.3f, slowest %.3f" % [_at(yards,0.0),_at(yards,0.5),_at(yards,1.0)])
	# The chunks asked for while it read: a task's own time on its worker (a
	# wall time, not CPU time) and the way from the request to resident ground.
	var tasks := _sorted(_task_ms)
	var waits := _sorted(_wait_ms)
	var flights := _in_flight.duplicate()
	flights.sort()
	var ticks := 0
	for value: int in _ticks: ticks += value
	print("PLAY streaming: %d chunks asked for, %d resident (%.1f a minute); generation tasks in flight: median %d, most %d; a task's own time ms: median %.0f, p95 %.0f, max %.0f; request to resident ms: median %.0f, p95 %.0f, max %.0f; %d physics ticks in %d frames" % [
		_asked,waits.size(),60000.0*waits.size()/maxf(_at_ms[count-1],1.0),flights[flights.size()/2] if not flights.is_empty() else 0,flights[flights.size()-1] if not flights.is_empty() else 0,
		_at(tasks,0.5),_at(tasks,0.95),_at(tasks,1.0),_at(waits,0.5),_at(waits,0.95),_at(waits,1.0),ticks,count])
	var cache: ChunkCache = world.runtime.cache if world.runtime!=null else null
	var hit_tasks := _sorted(_hit_task_ms)
	var hit_waits := _sorted(_hit_wait_ms)
	print("PLAY chunk cache: %s; of the chunks above %d from the cache: a task's own time ms: median %.0f, p95 %.0f, max %.0f; request to resident ms: median %.0f, p95 %.0f, max %.0f" % [
		cache.report() if cache!=null else "OFF",hit_waits.size(),_at(hit_tasks,0.5),_at(hit_tasks,0.95),_at(hit_tasks,1.0),_at(hit_waits,0.5),_at(hit_waits,0.95),_at(hit_waits,1.0)])

## The slowest frames with their parts.
func _worst() -> void:
	var order := range(_frame_ms.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _frame_ms[a]>_frame_ms[b])
	for index: int in order.slice(0,WORST):
		var parts := PackedStringArray()
		for column in range(_phase_count): parts.append("%s %.1f" % [FramePhases.PHASES[column],_phase_ms[index*_phase_count+column]])
		var before := maxi(0,index-1)
		var drawn := PackedStringArray()
		for column in range(RENDER_MONITORS.size()):
			var here := _render[index*RENDER_MONITORS.size()+column]
			drawn.append("%s %d (%+d)" % [RENDER_MONITORS[column][0],here,here-_render[before*RENDER_MONITORS.size()+column]])
		print("PLAY slow frame %d at %.1f s, %.1f ms: %s; world step %.1f (slowest job %s %.1f), %d jobs waiting, chunks %+d, creatures %+d; %s" % [index,_at_ms[index]/1000.0,_frame_ms[index],", ".join(parts),
			_step_ms[index],_job_names[index],_job_ms[index],_waiting[index],_residents[index]-_residents[before],_creatures[index]-_creatures[before],", ".join(drawn)])

func _write_rows(path: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		print("PLAY: cannot write %s" % path); return
	var head := PackedStringArray(["frame","at_ms","frame_ms"])
	for name: String in FramePhases.PHASES: head.append(name.replace(" ","_"))
	head.append_array(PackedStringArray(["step_ms","job","job_ms","waiting","residents","creatures","yard_ms","ticks","in_flight","generated"]))
	for monitor: Array in RENDER_MONITORS: head.append(str(monitor[0]))
	head.append_array(PackedStringArray(["drawn","arrived","resident_ms","listeners_ms","first_ticks_ms","pre_ms","probe"]))
	file.store_line(",".join(head))
	for index in range(_frame_ms.size()):
		var row := PackedStringArray([str(index),"%.3f" % _at_ms[index],"%.3f" % _frame_ms[index]])
		for column in range(_phase_count): row.append("%.3f" % _phase_ms[index*_phase_count+column])
		row.append_array(PackedStringArray(["%.3f" % _step_ms[index],_job_names[index],"%.3f" % _job_ms[index],str(_waiting[index]),str(_residents[index]),str(_creatures[index]),"%.3f" % _yard_ms[index],str(_ticks[index]),str(_in_flight[index]),str(_generated[index])]))
		for column in range(RENDER_MONITORS.size()): row.append(str(_render[index*RENDER_MONITORS.size()+column]))
		row.append_array(PackedStringArray([str(_drawn[index]),_arrived[index],"%.3f" % _resident_ms[index],"%.3f" % _listeners_ms[index],"%.3f" % _stamped[index],"%.3f" % _pre[index],str(_probed[index])]))
		file.store_line(",".join(row))
	print("PLAY rows: %s" % path)
