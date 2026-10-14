class_name CreatureFrameLoader
extends Node
## Loads a creature library's frames on threads before its first creature
## spawns (performance package 2, 2026-10-09): built on first sight, a library
## of 1200 to 1900 frames stalled the frame of its first spawn. A library
## stays lazy, as SharedPreload leaves it: it loads when a chunk first plans
## a creature of it, and the spawn waits for it.
##
## The loaded frames stay referenced here until the creature's own library
## holds them, so its build finds every frame cached.
##
## Once a library's frames are loaded its tables and SpriteFrames are built on
## a worker too (performance package 5b, 2026-10-11: the build took 8 to
## 11 ms of the first spawn's frame) and adopted on the main thread before
## the waiting spawn runs. A builder reads files and cached frames only and
## returns its result; nothing shared is written off the main thread.
##
## A headless run loads nothing ahead (its dummy renderer cannot take
## textures from loader threads, SharedPreload): a request runs at once and
## the library builds on the main thread as before.
##
## Every creature, and what it flings or leaves, comes into the world through
## a request (the user's word, 2026-10-13: a fix holds for every existing and
## future mob, Ancient and Elemental). A class that builds its library on the
## main thread at first use says so (`built_on_use`). A root no request had
## named is kept in `unannounced`: a spawn path that passes the loader by. A
## root that was named and built on the main thread all the same, in a run
## with loader threads, is kept in `late`: a frame failed to load, or the
## spawn did not wait. A request is no proof that a library was ready; these
## two lists are. test_creature_frame_loader and measure_play.gd read them,
## and the test refuses a library builder in a file that is not known here.

## Requests running at the same time, over all libraries.
const IN_FLIGHT := 16
const NO_TASK := -1
const SHARED_NAME := "FigureLoader"

## The roots a request has named in this run; those a class built on the
## main thread with no request before it; and those it built there although
## a request had named them (runs with loader threads only).
static var asked := {}
static var unannounced: PackedStringArray = []
static var late: PackedStringArray = []

var threaded := threads()
## Library root -> [build, adopt] or [build, adopt, paths] for the libraries
## that are not a FragmentMob's: build(root) runs on a worker, adopt(root,
## built) on the main thread, paths(root) names the textures the library is
## built from where `frame_paths` does not (an Ancient's strips).
var builders := {}
## Library root -> {paths, next, kept, open, failed, task, built, ready}: its
## frame paths, the next one to request, the loaded frames, the requests
## still running, whether a frame failed, the build's task (NO_TASK before),
## the holder its worker alone writes its result to (read after the wait),
## and whether the library is settled (adopted, or left to the class).
var _libraries := {}
var _flying: Array[Dictionary] = []
## Calls waiting for their libraries: {roots, then}.
var _waiting: Array[Dictionary] = []

func _ready() -> void:
	set_process(false)

## The textures a library builds from: the pages of its sheets
## (CreatureSheets), or every frame its json names, its clips in each
## direction.
static func frame_paths(root: String) -> PackedStringArray:
	var paths := PackedStringArray()
	if not FragmentMob.library_exists(root): return paths
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	if not parsed is Dictionary or not parsed.get("timing_ms") is Dictionary or not parsed.get("directions") is Array: return paths
	var pages := CreatureSheets.page_paths(root,CreatureSheets.table(root,parsed))
	if not pages.is_empty(): return pages
	for clip: String in parsed.timing_ms:
		var durations: Variant = parsed.timing_ms[clip]
		if not durations is Array: continue
		for direction: Variant in parsed.directions:
			for index in range(durations.size()):
				paths.append(root+clip+"/"+str(direction)+"/frame_%02d.png" % index)
	return paths

func loaded(root: String) -> bool:
	if not threaded or held(root): return true
	var library: Dictionary = _libraries.get(root,{})
	return not library.is_empty() and bool(library.ready)

## Whether a creature class holds the library of `root` already (another
## loader built it, or the class itself): then it is not loaded again. The
## libraries with their own builder (`builders`) keep their own way.
func held(root: String) -> bool:
	return not builders.has(root) and FragmentMob._libraries.has(root)

func _frames_loaded(library: Dictionary) -> bool:
	return int(library.next)>=library.paths.size() and int(library.open)==0

## Builds a library (worker) into `holder`, which nothing else touches
## until the task is waited for.
static func _build(root: String, build: Callable, holder: Array) -> void:
	holder[0] = build.call(root)

## Starts the build of a library whose frames are loaded and adopts a
## finished one.
func _advance_build(root: String, library: Dictionary) -> void:
	if bool(library.ready) or not _frames_loaded(library): return
	# A library without frames or with a failed one is left to its class's
	# own build on the main thread, which fails closed as before.
	if library.paths.is_empty() or bool(library.failed):
		library.ready = true
		return
	if int(library.task)==NO_TASK:
		var build: Callable = builders[root][0] if builders.has(root) else FragmentMob.build_library
		library.task = WorkerThreadPool.add_task(_build.bind(root,build,library.built),false,"Creature library")
		return
	if not WorkerThreadPool.is_task_completed(int(library.task)): return
	WorkerThreadPool.wait_for_task_completion(int(library.task))
	if builders.has(root): (builders[root][1] as Callable).call(root,library.built[0])
	else: FragmentMob.adopt_library(root,library.built[0])
	library.built = [null]
	library.ready = true

## Whether this run loads on threads (a headless one cannot).
static func threads() -> bool:
	return DisplayServer.get_name()!="headless"

## The loader of the figures that spawn past a MobDirector (Ancients,
## Elementals): one below `owner`, made on first use.
static func of(owner: Node) -> CreatureFrameLoader:
	var found := owner.get_node_or_null(SHARED_NAME) as CreatureFrameLoader
	if found==null:
		found = CreatureFrameLoader.new()
		found.name = SHARED_NAME
		owner.add_child(found)
	return found

## A creature's class built the library of `root` itself, on the main thread.
static func built_on_use(root: String) -> void:
	if not asked.has(root):
		if not unannounced.has(root): unannounced.append(root)
	elif threads() and not late.has(root): late.append(root)

## Calls `then` once every library of `roots` is loaded (at once when they are).
func request(roots: Array[String], then: Callable) -> void:
	for root: String in roots:
		asked[root] = true
		if threaded and not _libraries.has(root) and not held(root):
			var builder: Array = builders.get(root,[])
			var paths: PackedStringArray = (builder[2] as Callable).call(root) if builder.size()>2 else frame_paths(root)
			_libraries[root] = {"paths":paths,"next":0,"kept":[],"open":0,"failed":false,"task":NO_TASK,"built":[null],"ready":false}
	if roots.all(loaded):
		then.call()
		return
	_waiting.append({"roots":roots,"then":then})
	set_process(true)

func _process(_delta: float) -> void:
	for flight: Dictionary in _flying.duplicate():
		var status := ResourceLoader.load_threaded_get_status(flight.path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var library: Dictionary = _libraries[flight.root]
		# A frame that fails is left to the library's own build, which fails closed.
		if status==ResourceLoader.THREAD_LOAD_LOADED: library.kept.append(ResourceLoader.load_threaded_get(flight.path))
		else:
			library.failed = true
			push_warning("Creature frame failed to load: "+str(flight.path))
		library.open = int(library.open)-1
		_flying.erase(flight)
	for root: String in _libraries:
		var library: Dictionary = _libraries[root]
		while _flying.size()<IN_FLIGHT and int(library.next)<library.paths.size():
			var path: String = library.paths[int(library.next)]
			library.next = int(library.next)+1
			if ResourceLoader.load_threaded_request(path)!=OK:
				library.failed = true
				continue
			library.open = int(library.open)+1
			_flying.append({"root":root,"path":path})
	var building := false
	for root: String in _libraries:
		_advance_build(root,_libraries[root])
		building = building or not bool(_libraries[root].ready)
	for wait: Dictionary in _waiting.duplicate():
		if not wait.roots.all(loaded): continue
		_waiting.erase(wait)
		# Whoever asked may be gone by now (a stage whose world closed while its figure loaded).
		if (wait.then as Callable).is_valid(): wait.then.call()
	if _waiting.is_empty() and _flying.is_empty() and not building: set_process(false)

## A build still running holds this node's dictionaries: wait for it.
func _exit_tree() -> void:
	for library: Dictionary in _libraries.values():
		if int(library.task)!=NO_TASK and not bool(library.ready): WorkerThreadPool.wait_for_task_completion(int(library.task))
