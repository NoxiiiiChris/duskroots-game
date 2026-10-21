class_name CreatureFrameLoader
extends Node
## Loads a creature library's frames on threads before its first creature
## spawns (performance package 2, 2026-10-09): built on first sight, a library
## of 1200 to 1900 frames stalled the frame of its first spawn. A library
## stays lazy, as SharedPreload leaves it: it loads when a chunk a ring beyond
## the resident area first plans a creature of it (KindsAhead, 2026-10-15),
## so the spawn finds it loaded; one that still has to wait is noted.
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
##
## Every request names its owner (2026-10-15, CreatureLibraries): a chunk
## that plans a kind, a cave from its way in, a stage, a companion. A library
## nobody owns any more is released after a grace, and this loader drops the
## textures it kept for it (`forget`). A key's generation is read at the
## request: a load or a build of a released generation is drained, never
## adopted. `library.json` itself is loaded on a thread first: nothing is read
## from a file on the main thread at a request. A library with a frame that
## failed to load is FAILED: no class builds it on the main thread in play,
## the spawns that wait for it are skipped (`failed`) and it is noted in
## `failed_roots`.

## Requests running at the same time, over all libraries.
const IN_FLIGHT := 16
const NO_TASK := -1
const SHARED_NAME := "FigureLoader"
## The file every library's paths are named from.
const LIBRARY_FILE := "library.json"

## The roots a request has named in this run; those a class built on the
## main thread with no request before it; and those it built there although
## a request had named them (runs with loader threads only).
static var asked := {}
static var unannounced: PackedStringArray = []
static var late: PackedStringArray = []
## The libraries that failed to load (a frame or their library.json).
static var failed_roots: PackedStringArray = []

var threaded := threads()
## Library root -> [build, adopt] or [build, adopt, paths] for the libraries
## not in the Creature store: build(root) runs on a worker, adopt(root,
## built) on the main thread, paths(root, data) names the textures the library
## is built from where `frame_paths_of` does not (an Ancient's strips).
var builders := {}
## Library root -> {generation, data, paths, next, kept, open, failed, task,
## built, ready}: the key's generation at the request, its library.json's data
## (null before it is loaded), its frame paths, the next one to request, the
## loaded frames, the requests still running, whether a frame failed, the
## build's task (NO_TASK before), the holder its worker alone writes its
## result to (read after the wait), and whether the library is settled
## (adopted, or failed).
var _libraries := {}
## Threaded loads running: {root, path, generation, json}.
var _flying: Array[Dictionary] = []
## Builds of released generations still running: waited for, then dropped.
var _draining: Array[int] = []
## Calls waiting for their libraries: {roots, then}.
var _waiting: Array[Dictionary] = []

func _ready() -> void:
	CreatureLibraries.listen(self)
	set_process(false)

## The textures a library builds from: the pages of its sheets
## (CreatureSheets), or every frame its json names, its clips in each
## direction. Reads its library.json on the calling thread (tests, tools):
## a request names them from the data its thread loaded (`frame_paths_of`).
static func frame_paths(root: String) -> PackedStringArray:
	if not Creature.library_exists(root): return PackedStringArray()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+LIBRARY_FILE))
	return frame_paths_of(root,parsed if parsed is Dictionary else {})

## `frame_paths` from the parsed library.json `data`, for the backend a load
## job chose (LookContract.backend; -1: chosen here).
static func frame_paths_of(root: String, data: Dictionary, backend: int = -1) -> PackedStringArray:
	var paths := PackedStringArray()
	var chosen: int = LookContract.backend(root,data) if backend<0 else backend
	# A job that chose the sheets names their pages, whatever was released since.
	if chosen==LookContract.Backend.SHEETS: return CreatureSheets.page_paths(root,CreatureSheets.table(root,data,false,false))
	# An export in the look contract's own format, or a layered one of strips,
	# names its frames (each strip once) in its channels.
	if data.get("channels") is Array or LookContract.layered(data): return LookContract.frame_paths(LookContract.channels_of(root,data))
	if not data.get("timing_ms") is Dictionary or not data.get("directions") is Array: return paths
	for clip: String in data.timing_ms:
		var durations: Variant = data.timing_ms[clip]
		if not durations is Array: continue
		for direction: Variant in data.directions:
			for index in range(durations.size()):
				paths.append(root+clip+"/"+str(direction)+"/frame_%02d.png" % index)
	return paths

func loaded(root: String) -> bool:
	if not threaded or held(root): return true
	var library: Dictionary = _libraries.get(root,{})
	return not library.is_empty() and bool(library.ready)

## Whether the library of `root` failed to load in this loader: a spawn that
## waited for it is skipped (fails closed), never built on the main thread.
func failed(root: String) -> bool:
	var library: Dictionary = _libraries.get(root,{})
	return not library.is_empty() and bool(library.ready) and bool(library.failed)

## Whether a creature class holds the library of `root` already (this or
## another loader built it, or the class itself): then it is not loaded again.
func held(root: String) -> bool:
	return CreatureLibraries.held(root)

func _frames_loaded(library: Dictionary) -> bool:
	return library.data!=null and int(library.next)>=library.paths.size() and int(library.open)==0

## Builds a library (worker) into `holder`, which nothing else touches
## until the task is waited for.
static func _build(root: String, build: Callable, holder: Array) -> void:
	holder[0] = build.call(root)

## Starts the build of a library whose frames are loaded and adopts a
## finished one.
func _advance_build(root: String, library: Dictionary) -> void:
	if bool(library.ready) or not _frames_loaded(library): return
	# A library without frames or with a failed one is FAILED: no build, and
	# the spawns that waited for it are skipped.
	if library.paths.is_empty() or bool(library.failed):
		library.failed = true
		library.ready = true
		if not failed_roots.has(root): failed_roots.append(root)
		push_warning("CreatureFrameLoader: the library of %s failed to load; its spawns are skipped" % root)
		return
	if int(library.task)==NO_TASK:
		var build: Callable = builders[root][0] if builders.has(root) else Callable(CreatureLibraryBuilder,"build_library").bind(int(library.get("backend",-1)))
		library.task = WorkerThreadPool.add_task(_build.bind(root,build,library.built),false,"Creature library")
		return
	if not WorkerThreadPool.is_task_completed(int(library.task)): return
	WorkerThreadPool.wait_for_task_completion(int(library.task))
	library.task = NO_TASK
	# A build of the one builder that failed (a frame of another size, a pose
	# that names nothing) is FAILED as a frame that failed to load is: never
	# adopted, its spawns skipped (Codex, read q).
	if not builders.has(root) and int(library.generation)==CreatureLibraries.generation(root) and not (library.built[0] is Dictionary and LookContract.loaded(library.built[0])):
		library.built = [null]
		library.failed = true
		library.ready = true
		if not failed_roots.has(root): failed_roots.append(root)
		push_warning("CreatureFrameLoader: the library of %s failed to build; its spawns are skipped" % root)
		return
	if int(library.generation)==CreatureLibraries.generation(root):
		if builders.has(root): (builders[root][1] as Callable).call(root,library.built[0])
		else: Creature.adopt_library(root,library.built[0])
		# A library that loads after an earlier failure spawns again (Codex, read m).
		failed_roots.erase(root)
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

## Calls `then` once every library of `roots` is loaded (at once when they
## are). `owner` owns them from now on under `role` (CreatureLibraries), until
## it drops the role or is freed: a request names who keeps the libraries.
func request(roots: Array[String], then: Callable, owner: Object, role: String = "") -> void:
	for root: String in roots:
		asked[root] = true
		CreatureLibraries.own(root,owner,role)
		if threaded and not _libraries.has(root) and not held(root):
			_libraries[root] = {"generation":CreatureLibraries.generation(root),"data":null,"paths":PackedStringArray(),"next":0,"kept":[],"open":0,
				"failed":false,"task":NO_TASK,"built":[null],"ready":false,"json":false,"backend":-1}
	if roots.all(loaded):
		then.call()
		return
	_waiting.append({"roots":roots,"then":then})
	set_process(true)

## The key was released (CreatureLibraries): the textures kept for it go, a
## build still running is drained, a load still running is dropped when done.
func forget(key: String) -> void:
	# Whoever still waited for it owned it no more (it was released without owners).
	_waiting = _waiting.filter(func(wait: Dictionary) -> bool: return not (wait.roots as Array).has(key))
	# A failure belongs to the released generation: the next request tries again.
	failed_roots.erase(key)
	var library: Dictionary = _libraries.get(key,{})
	if library.is_empty(): return
	if int(library.task)!=NO_TASK: _draining.append(int(library.task))
	_libraries.erase(key)

## The data of a library.json another library of this loader loaded already
## (a root and its parts share it), or null.
func _json_of(file: String) -> Variant:
	for key: String in _libraries:
		var library: Dictionary = _libraries[key]
		if library.data is Dictionary and not (library.data as Dictionary).is_empty() and CreatureLibraries.root_of(key)+LIBRARY_FILE==file: return library.data
	return null

## The paths a library builds from, named from its loaded library.json. A
## library of the one builder (CreatureLibraryBuilder) keeps the backend
## chosen here for its whole job: its build reads what was loaded, never the
## other backend (the creature look's contract; Codex, read p).
func _paths_of(root: String, data: Dictionary) -> PackedStringArray:
	var builder: Array = builders.get(root,[])
	if builder.size()>2: return (builder[2] as Callable).call(root,data)
	var library: Dictionary = _libraries.get(root,{})
	var backend := LookContract.backend(root,data)
	if not library.is_empty(): library.backend = backend
	return frame_paths_of(root,data,backend)

func _process(_delta: float) -> void:
	for flight: Dictionary in _flying.duplicate():
		var status := ResourceLoader.load_threaded_get_status(flight.path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_flying.erase(flight)
		# Taken in every case, a failed load too: a request's token goes only
		# with its get (READ: resource_loader.cpp, load_threaded_get; Codex, read m).
		var taken: Resource = ResourceLoader.load_threaded_get(flight.path)
		var result: Variant = taken if status==ResourceLoader.THREAD_LOAD_LOADED else null
		var library: Dictionary = _libraries.get(flight.root,{})
		# A load of a released generation is dropped.
		if library.is_empty() or int(library.generation)!=int(flight.generation): continue
		library.open = int(library.open)-1
		if bool(flight.json):
			var data: Variant = (result as JSON).data if result is JSON else null
			if data is Dictionary:
				library.data = data
				library.paths = _paths_of(flight.root,data)
			else:
				library.data = {}
				library.failed = true
		elif result!=null: library.kept.append(result)
		else:
			library.failed = true
			push_warning("Creature frame failed to load: "+str(flight.path))
	for root: String in _libraries:
		var library: Dictionary = _libraries[root]
		if not bool(library.json) and _flying.size()<IN_FLIGHT:
			# Its library.json first, on a thread: the paths are named from it.
			# A part of a library (an Ancient's ground set) shares its root's file.
			var file := CreatureLibraries.root_of(root)+LIBRARY_FILE
			var known: Variant = _json_of(file)
			if known!=null:
				library.json = true
				library.data = known
				library.paths = _paths_of(root,known)
			elif not _flying.any(func(flight: Dictionary) -> bool: return flight.path==file):
				library.json = true
				if ResourceLoader.load_threaded_request(file)==OK:
					library.open = int(library.open)+1
					_flying.append({"root":root,"path":file,"generation":library.generation,"json":true})
				else:
					library.data = {}
					library.failed = true
		while library.data!=null and _flying.size()<IN_FLIGHT and int(library.next)<library.paths.size():
			var path: String = library.paths[int(library.next)]
			library.next = int(library.next)+1
			if ResourceLoader.load_threaded_request(path)!=OK:
				library.failed = true
				continue
			library.open = int(library.open)+1
			_flying.append({"root":root,"path":path,"generation":library.generation,"json":false})
	var building := false
	for root: String in _libraries:
		_advance_build(root,_libraries[root])
		building = building or not bool(_libraries[root].ready)
	for index in range(_draining.size()-1,-1,-1):
		if not WorkerThreadPool.is_task_completed(_draining[index]): continue
		WorkerThreadPool.wait_for_task_completion(_draining[index])
		_draining.remove_at(index)
	for wait: Dictionary in _waiting.duplicate():
		if not wait.roots.all(loaded): continue
		_waiting.erase(wait)
		# Whoever asked may be gone by now (a stage whose world closed while its figure loaded).
		if (wait.then as Callable).is_valid(): wait.then.call()
	if _waiting.is_empty() and _flying.is_empty() and _draining.is_empty() and not building: set_process(false)

## A build still running holds this node's dictionaries and a threaded load
## its token: both are settled before the loader is freed. Leaving the tree
## ends nothing (a cave parks the overworld's director with its loader, Codex
## read m): what runs goes on and is taken when the loader is back.
func _notification(what: int) -> void:
	if what!=NOTIFICATION_PREDELETE: return
	for library: Dictionary in _libraries.values():
		if int(library.task)!=NO_TASK: WorkerThreadPool.wait_for_task_completion(int(library.task))
	for task: int in _draining: WorkerThreadPool.wait_for_task_completion(task)
	_draining.clear()
	# Threaded loads still running are taken, so their tokens go.
	for flight: Dictionary in _flying: ResourceLoader.load_threaded_get(flight.path)
	_flying.clear()
