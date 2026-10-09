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
## A headless run loads nothing ahead (its dummy renderer cannot take
## textures from loader threads, SharedPreload): a request runs at once and
## the library builds on the main thread as before.

## Requests running at the same time, over all libraries.
const IN_FLIGHT := 16

var threaded := DisplayServer.get_name()!="headless"
## Library root -> {paths, next, kept, open}: its frame paths, the next one
## to request, the loaded frames and the requests still running.
var _libraries := {}
var _flying: Array[Dictionary] = []
## Calls waiting for their libraries: {roots, then}.
var _waiting: Array[Dictionary] = []

func _ready() -> void:
	set_process(false)

## Every frame a library's json names: its clips in each direction.
static func frame_paths(root: String) -> PackedStringArray:
	var paths := PackedStringArray()
	if not FragmentMob.library_exists(root): return paths
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	if not parsed is Dictionary or not parsed.get("timing_ms") is Dictionary or not parsed.get("directions") is Array: return paths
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
	return not library.is_empty() and int(library.next)>=library.paths.size() and int(library.open)==0

## Calls `then` once every library of `roots` is loaded (at once when they are).
func request(roots: Array[String], then: Callable) -> void:
	for root: String in roots:
		if threaded and not _libraries.has(root):
			_libraries[root] = {"paths":frame_paths(root),"next":0,"kept":[],"open":0}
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
		else: push_warning("Creature frame failed to load: "+str(flight.path))
		library.open = int(library.open)-1
		_flying.erase(flight)
	for root: String in _libraries:
		var library: Dictionary = _libraries[root]
		while _flying.size()<IN_FLIGHT and int(library.next)<library.paths.size():
			var path: String = library.paths[int(library.next)]
			library.next = int(library.next)+1
			if ResourceLoader.load_threaded_request(path)!=OK: continue
			library.open = int(library.open)+1
			_flying.append({"root":root,"path":path})
	for wait: Dictionary in _waiting.duplicate():
		if not wait.roots.all(loaded): continue
		_waiting.erase(wait)
		wait.then.call()
	if _waiting.is_empty() and _flying.is_empty(): set_process(false)
