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

## Requests running at the same time, over all libraries.
const IN_FLIGHT := 16
const NO_TASK := -1

var threaded := DisplayServer.get_name()!="headless"
## Library root -> [build, adopt] for the libraries that are not a
## FragmentMob's: build(root) runs on a worker, adopt(root, built) on the
## main thread.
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
	if not threaded: return true
	var library: Dictionary = _libraries.get(root,{})
	return not library.is_empty() and bool(library.ready)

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

## Calls `then` once every library of `roots` is loaded (at once when they are).
func request(roots: Array[String], then: Callable) -> void:
	for root: String in roots:
		if threaded and not _libraries.has(root):
			_libraries[root] = {"paths":frame_paths(root),"next":0,"kept":[],"open":0,"failed":false,"task":NO_TASK,"built":[null],"ready":false}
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
		wait.then.call()
	if _waiting.is_empty() and _flying.is_empty() and not building: set_process(false)

## A build still running holds this node's dictionaries: wait for it.
func _exit_tree() -> void:
	for library: Dictionary in _libraries.values():
		if int(library.task)!=NO_TASK and not bool(library.ready): WorkerThreadPool.wait_for_task_completion(int(library.task))
