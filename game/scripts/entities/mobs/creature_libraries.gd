class_name CreatureLibraries
extends RefCounted
## One lifetime for every creature library (the user's word, 2026-10-15:
## owner counting "nicht nur von Gaiathyr, sondern für alle bisherigen und
## künftigen Ancients und Mobs, welche sowas brauchen"). Before it a library
## stayed until the app quit: the class caches are static and the app's
## loader kept every texture it loaded (Gaiathyr's 3,598.8 MB of strips).
##
## A key is a library root, or a part of one (`part`: an Ancient's ground
## set). Whoever keeps a key past its request owns it: a chunk that plans a
## kind (an owner object with a role, dropped by name when the chunk leaves),
## a cave's passage, a stage, the companion, a figure (its base and the ground
## sets round it, AncientGround). Owners are held weakly: an owner freed
## without a word is found by the sweep. A key without owners for GRACE_S is
## released: the class that holds it drops it (its `on_release` callables),
## every loader drops the textures it kept for it, and the key's generation
## goes up, so a load or a build of the older generation still running is
## drained and never adopted.
##
## Fail-safe ("bruchsicher"): ownership is taken at the request
## (CreatureFrameLoader.request names its owner, a required parameter), and
## every spawn in play waits for one. A library a class built on use without
## a request (tests, captures; noted by CreatureFrameLoader.built_on_use) has
## no owner and goes after the grace; a creature that shows it keeps its
## SpriteFrames, so it never shows an empty frame.

## Seconds a key stays held after its last owner left (a creature that dies
## and another of its kind that comes; a chunk that leaves and comes back).
const GRACE_S := 20.0
## How often owners that no longer exist are looked for (s).
const SWEEP_S := 1.0
## The separator of a part's key: `<root>#<part>`.
const PART := "#"

## key -> {owners: {owner key: WeakRef}, since: the sweep's time when it was
## first found without owners (-1: owned, or not looked at since), release:
## Array[Callable]}
static var _entries := {}
## key -> its generation, kept beyond a release (a later request starts above it).
static var _generations := {}
## The loaders that keep textures by key (WeakRef), told at a release.
static var _loaders: Array[WeakRef] = []
static var _last_sweep := -INF
## Every key released in this run, in order (tests and the measuring tool).
static var released: PackedStringArray = []

## The key of `root`'s part `name`.
static func part(root: String, name: String) -> String:
	return root+PART+name

## The library root of a key.
static func root_of(key: String) -> String:
	return key.get_slice(PART,0)

static func _entry(key: String) -> Dictionary:
	if not _entries.has(key): _entries[key] = {"owners":{},"since":-1.0,"release":[] as Array[Callable]}
	return _entries[key]

static func _now() -> float:
	return Time.get_ticks_msec()/1000.0

static func _owner_key(owner: Object, role: String) -> String:
	return "%d|%s" % [owner.get_instance_id(),role]

## `owner` uses `key` from now on (under `role`, so one owner can hold a key
## for several reasons and drop each by name).
static func own(key: String, owner: Object, role: String = "") -> void:
	if owner==null or key.is_empty(): return
	var entry := _entry(key)
	entry.owners[_owner_key(owner,role)] = weakref(owner)
	entry.since = -1.0

## `owner` no longer uses `key` under `role`.
static func disown(key: String, owner: Object, role: String = "") -> void:
	if owner==null or not _entries.has(key): return
	# The grace starts at the next sweep that finds the key without owners.
	(_entries[key].owners as Dictionary).erase(_owner_key(owner,role))

## `owner` drops every key it holds under `role`.
static func disown_role(owner: Object, role: String) -> void:
	if owner==null: return
	for key: String in _entries.keys(): disown(key,owner,role)

## Whether `owner` holds `key` under `role` (and still exists).
static func owned_by(key: String, owner: Object, role: String = "") -> bool:
	if owner==null or not _entries.has(key): return false
	var held: WeakRef = (_entries[key].owners as Dictionary).get(_owner_key(owner,role))
	return held!=null and held.get_ref()!=null

## The owners of `key` that still exist.
static func owners(key: String) -> int:
	if not _entries.has(key): return 0
	var count := 0
	for held: WeakRef in (_entries[key].owners as Dictionary).values():
		if held.get_ref()!=null: count += 1
	return count

## Whether a class holds `key` (it said how to drop it).
static func held(key: String) -> bool:
	return _entries.has(key) and not (_entries[key].release as Array).is_empty()

## A class holds `key` now: `release` drops what it keeps of it.
static func on_release(key: String, release: Callable) -> void:
	var entry := _entry(key)
	for known: Callable in entry.release:
		if known==release: return
	entry.release.append(release)

## The key's generation: a result of an older one is not adopted.
static func generation(key: String) -> int:
	return int(_generations.get(key,0))

## A loader that keeps textures by key: told when a key is released.
static func listen(loader: Object) -> void:
	for known: WeakRef in _loaders:
		if known.get_ref()==loader: return
	_loaders.append(weakref(loader))

## Drops owners that no longer exist and releases every key that has been
## without owners for GRACE_S; at most once every SWEEP_S unless `force`.
static func sweep(now: float = -1.0, force: bool = false) -> PackedStringArray:
	var at := _now() if now<0.0 else now
	var due := PackedStringArray()
	if not force and at-_last_sweep<SWEEP_S: return due
	_last_sweep = at
	for key: String in _entries.keys():
		var entry: Dictionary = _entries[key]
		for owner_key: String in (entry.owners as Dictionary).keys():
			if (entry.owners[owner_key] as WeakRef).get_ref()==null: entry.owners.erase(owner_key)
		if not (entry.owners as Dictionary).is_empty():
			entry.since = -1.0
			continue
		if float(entry.since)<0.0: entry.since = at
		if at-float(entry.since)>=GRACE_S: due.append(key)
	for key: String in due: release(key)
	return due

## Releases `key` now: its class drops it, every loader drops its textures,
## the generation goes up. Its owners (none, unless a test says so) are gone.
static func release(key: String) -> void:
	if not _entries.has(key): return
	var entry: Dictionary = _entries[key]
	_entries.erase(key)
	_generations[key] = generation(key)+1
	for drop: Callable in entry.release:
		if drop.is_valid(): drop.call(key)
	for loader_ref: WeakRef in _loaders.duplicate():
		var loader: Object = loader_ref.get_ref()
		if loader==null:
			_loaders.erase(loader_ref)
			continue
		loader.call("forget",key)
	released.append(key)

## Keeps the sweep going below `owner` (the app): one Sweep node, made once.
static func start(owner: Node) -> void:
	if owner.get_node_or_null(Sweep.NAME)==null: owner.add_child(Sweep.new())

## Sweeps once every SWEEP_S (CreatureLibraries.sweep throttles itself).
class Sweep extends Node:
	const NAME := "CreatureLibrarySweep"

	func _ready() -> void:
		name = NAME

	func _process(_delta: float) -> void:
		CreatureLibraries.sweep()

## Tests: everything forgotten.
static func clear() -> void:
	_entries.clear()
	_generations.clear()
	_loaders.clear()
	released.clear()
	_last_sweep = -INF
