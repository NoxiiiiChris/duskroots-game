class_name SharedPreload
extends Node
## Loads on threads, from the title on, what every world needs before it can
## start (A4.95): the textures of the prop registry, which the world's prop
## catalogue otherwise loads one by one on the main thread when a world
## opens. The loaded resources stay referenced here, so the catalogue of
## every later world finds them cached.
##
## Only a few requests are in flight at once; the rest waits its turn, so the
## title stays smooth. Creature libraries are not preloaded: they are large
## and belong to biomes a player may never visit.
##
## A headless run (tests, a dedicated server) loads the same paths on the
## main thread, a few per frame: its dummy renderer cannot take textures
## from loader threads (texture errors at random, measured 2026-10-08).

## Requests running at the same time.
const IN_FLIGHT := 16
## Texture fields of a prop registry entry.
const PROP_FIELDS: Array[String] = ["texture","normal_texture","crystal_mask","glow_mask"]
const SOUND_ROOT := "res://assets/runtime/audio/"

var paths := PackedStringArray()
## Finished requests, failed ones included (a failed one is reported once).
var done := 0
var failed := PackedStringArray()
## False in a headless run: plain loads on the main thread.
var threaded := DisplayServer.get_name()!="headless"
var _next := 0
var _flying: Array[String] = []
var _kept: Array[Resource] = []
var _masks_started := false
var _masks_taken := false

## (done, total) for LocalLoadJob: the textures, and the cover's tone masks
## as one more step.
func counters() -> Vector2i:
	return Vector2i(done+(1 if _masks_taken else 0),paths.size()+1)

func finished() -> bool:
	return _loaded() and _masks_taken

func _loaded() -> bool:
	return done>=paths.size()

func _ready() -> void:
	name = "SharedPreload"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if paths.is_empty(): paths = collect()

## Every texture the prop registry names, once, in registry order, then
## every sound's files (`sounds`). A path outside the runtime world folder
## is ignored (the catalogue rejects it too).
static func collect() -> PackedStringArray:
	var found := PackedStringArray()
	var seen := {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WorldPropCatalog.MANIFEST_PATH))
	var candidates: Array = []
	if parsed is Dictionary:
		for entry: Variant in parsed.get("props",[]):
			if not entry is Dictionary: continue
			for field: String in PROP_FIELDS: candidates.append(entry.get(field,""))
	for candidate: Variant in candidates:
		if not candidate is String or candidate=="" or seen.has(candidate): continue
		if not candidate.begins_with(WorldPropCatalog.RUNTIME_ROOT) or candidate.contains(".."): continue
		if not ResourceLoader.exists(candidate): continue
		seen[candidate] = true
		found.append(candidate)
	found.append_array(sounds())
	return found

## The files of every sound event (SfxCatalogue), once. An event's files
## were read when it was first played, on the main thread, in play: up to
## 4.7 ms an event, 162 of the 352 events over 1 ms (headless,
## tests/measure_sound_loads.gd, 2026-10-13); loaded here and kept, its
## first play finds them in the cache. A path outside the runtime audio
## folder is ignored.
static func sounds() -> PackedStringArray:
	var found := PackedStringArray()
	var seen := {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SfxCatalogue.PATH))
	if not parsed is Dictionary: return found
	for id: String in parsed:
		var entry: Variant = parsed[id]
		if not entry is Dictionary or not entry.get("files") is Array: continue
		for file: Variant in entry.files:
			if not file is String or seen.has(file): continue
			if not file.begins_with(SOUND_ROOT) or file.contains("..") or not ResourceLoader.exists(file): continue
			seen[file] = true
			found.append(file)
	return found

func _process(_delta: float) -> void:
	if _masks_started:
		if GroundCoverMasks.warm_taken():
			_masks_taken = true
			set_process(false)
		return
	if not threaded:
		_load_some()
		return
	for path: String in _flying.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(path))
		else:
			failed.append(path)
			push_warning("Preload failed: "+path)
		_flying.erase(path)
		done += 1
	while _flying.size()<IN_FLIGHT and _next<paths.size():
		var path := paths[_next]
		_next += 1
		if ResourceLoader.load_threaded_request(path)==OK:
			_flying.append(path)
		else:
			failed.append(path)
			done += 1
	if _loaded() and _flying.is_empty(): _finish()

## With every texture cached the shared catalogue is parsed here, on the
## title, so the first world finds it built; then the cover's tone masks
## are built on a worker (GroundCoverMasks.warm), so no biome's first
## quadrant waits for them.
func _finish() -> void:
	WorldPropCatalog.shared()
	GroundCoverMasks.warm()
	_masks_started = true

func _exit_tree() -> void:
	# A started worker task is always waited for.
	GroundCoverMasks.warm_taken(true)

## The headless way: IN_FLIGHT plain loads per frame.
func _load_some() -> void:
	for step in range(IN_FLIGHT):
		if _next>=paths.size(): break
		var resource := load(paths[_next])
		if resource!=null: _kept.append(resource)
		else: failed.append(paths[_next])
		_next += 1
		done += 1
	if _loaded(): _finish()
