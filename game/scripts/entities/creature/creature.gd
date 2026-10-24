class_name Creature
extends CharacterBody3D
## The thin base of every creature (Documentation/plan/creature-architecture.md
## sections 5 and 7.3, user 2026-10-15/17): the body (CharacterBody3D, the
## physics adapter), its facing, its kind's immutable traits (CreatureSpec)
## and accessors to the parts a kind is made of where it has them: its look
## (CreatureLook), its world contact (ActorContact), its record (Entity).
## Everything else is the kind's own and stays composed there: its tick and
## the order of it, its state machine or brain or command driver, home and
## flight, life rules, hit rules (no take_hit here: reacting to a hit, taking
## damage and being pushed are capabilities a kind brings), random draws.
## Nothing is built here: a kind calls the base where it does that work today.
##
## Throwing goes one way for every creature: `fling` hands a resolved
## ProjectileLaunch to whoever spawned it (`flung`, FragmentSpawner ->
## Flinging); the creature never touches the world itself.

signal flung(launch: ProjectileLaunch)

## Its kind's traits (null: a kind not in game/data/creatures/kinds.json).
var spec: CreatureSpec
## The OctantFacing direction it faces.
var facing := "south"
## Its parts, where its kind has them (null otherwise).
var creature_look: CreatureLook
var contact: ActorContact
var entity: Entity
## The ground effects it has left on a group of their own so far (GroundEffect:
## that group's id counts them, the same on every host).
var effect_groups := 0
## Throws noted as not named by their kind (once each).
static var _unnamed := {}
## Every kind's library (the one builder's load result: library.json and
## its SpriteFrames) by its export root, or by its load unit's key (an
## Ancient's ground set), shared by every individual of every kind and every
## thing flung; CreatureLibraries owns their lifetime.
static var _libraries: Dictionary = {}

## Its kind's traits by its kind's id (read once, shared).
func take_spec(kind_id: String) -> void:
	spec = CreatureSpec.of(kind_id)

## Throws `launch` (its spec must be one its kind names; a throw it does not
## name, or one of a creature without a known kind, is refused, said once:
## fails closed).
func fling(launch: ProjectileLaunch) -> void:
	if spec==null or not spec.throws_spec(launch.spec_id):
		var kind := spec.kind if spec!=null else "<no known kind>"
		var key := kind+"/"+launch.spec_id
		if not _unnamed.has(key):
			_unnamed[key] = true
			push_warning("Creature: a %s throws %s, which its kind does not name; refused" % [kind,launch.spec_id])
		return
	flung.emit(launch)

## Whether the runtime export of a creature exists (spawners fail closed).
static func library_exists(root: String) -> bool:
	return FileAccess.file_exists(root+"library.json")

## The library of `root`: the one held, else built here at once (the
## loader builds it ahead on a worker, `adopt_library`).
static func library_of(root: String) -> Dictionary:
	if not _libraries.has(root):
		CreatureFrameLoader.built_on_use(root)
		_libraries[root] = build_library(root)
		CreatureLibraries.on_release(root,Callable(Creature,"_drop"))
	return _libraries[root]

## The library held for `key` when it can be shown, else {}: a unit someone
## else loads (an Ancient's ground set, LookContract.set_key) is read here,
## never built.
static func held_library(key: String) -> Dictionary:
	var held: Dictionary = _libraries.get(key,{})
	return held if LookContract.loaded(held) else {}

## The library of `root` is no longer owned (CreatureLibraries): dropped.
static func _drop(root: String) -> void:
	_libraries.erase(root)

## The library of `root` from its files: touches no shared state, so
## CreatureFrameLoader builds it on a worker and hands it to adopt_library.
## The one builder of the creature look part (CreatureLibraryBuilder): its
## frames from the export's sheets where the job chose them (LookContract.
## backend), else from its single frames; a library that fails has none.
static func build_library(root: String) -> Dictionary:
	return CreatureLibraryBuilder.build_library(root)

## Main thread: takes a library built ahead, unless one is held already.
static func adopt_library(root: String, entry: Variant) -> void:
	if entry is Dictionary and not _libraries.has(root):
		_libraries[root] = entry
		CreatureLibraries.on_release(root,Callable(Creature,"_drop"))
